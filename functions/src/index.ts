/**
 * Firebase Cloud Functions for Velocity Pro subscription management
 *
 * This module exports all Cloud Functions:
 * - onPaystackWebhook: HTTP endpoint to receive Paystack webhook events
 * - checkSubscriptionExpiry: Scheduled function to revoke expired subscriptions
 */

import * as functions from "firebase-functions";
import * as admin from "firebase-admin";
import * as crypto from "crypto";

// Initialize Firebase Admin
admin.initializeApp();
const db = admin.firestore();

// Get Paystack secret key from environment config
const PAYSTACK_SECRET_KEY =
  functions.config().paystack?.secret_key ||
  process.env.PAYSTACK_SECRET_KEY ||
  "";

/**
 * Verifies the Paystack webhook signature
 */
function verifyPaystackSignature(payload: string, signature: string): boolean {
  if (!PAYSTACK_SECRET_KEY) {
    functions.logger.error("Paystack secret key not configured!");
    return false;
  }

  const hash = crypto
    .createHmac("sha512", PAYSTACK_SECRET_KEY)
    .update(payload)
    .digest("hex");

  return hash === signature;
}

/**
 * Find user by email in Firestore
 */
async function findUserByEmail(email: string): Promise<string | null> {
  const usersSnapshot = await db
    .collection("users")
    .where("email", "==", email.toLowerCase())
    .limit(1)
    .get();

  if (usersSnapshot.empty) {
    functions.logger.warn(`No user found with email: ${email}`);
    return null;
  }

  return usersSnapshot.docs[0].id;
}

/**
 * Activate Pro subscription for a user
 * Stores subscription data in subscriptions/{userId}, only sets isPro on user doc
 */
async function activateProSubscription(
  userId: string,
  customerCode: string,
  subscriptionCode: string,
  planCode: string,
  planType: string,
  amount: number,
  currency: string,
  nextChargeDate?: string
): Promise<void> {
  // Update user doc - ONLY isPro flag
  await db.collection("users").doc(userId).set(
    {
      isPro: true,
    },
    { merge: true }
  );

  // Store full subscription data in subscriptions collection
  await db
    .collection("subscriptions")
    .doc(userId)
    .set(
      {
        status: "active",
        paystackCustomerCode: customerCode,
        paystackSubscriptionCode: subscriptionCode,
        planCode: planCode,
        planType: planType,
        amount: amount,
        currency: currency,
        startDate: admin.firestore.FieldValue.serverTimestamp(),
        nextChargeDate: nextChargeDate || null,
        cancelledAt: null,
        cancellationReason: null,
      },
      { merge: true }
    );

  functions.logger.info(`Activated Pro subscription for user: ${userId}`);
}

/**
 * Revoke Pro subscription for a user
 */
async function revokeProSubscription(
  userId: string,
  reason: string
): Promise<void> {
  // Update user doc - ONLY isPro flag
  await db.collection("users").doc(userId).set(
    {
      isPro: false,
    },
    { merge: true }
  );

  // Update subscription status in subscriptions collection
  await db.collection("subscriptions").doc(userId).set(
    {
      status: "expired",
      cancelledAt: admin.firestore.FieldValue.serverTimestamp(),
      cancellationReason: reason,
    },
    { merge: true }
  );

  functions.logger.info(
    `Revoked Pro subscription for user: ${userId}, reason: ${reason}`
  );
}

/**
 * Add an in-app notification for a user
 */
async function addNotification(
  userId: string,
  type: string,
  title: string,
  message: string
): Promise<void> {
  await db.collection("notifications").doc(userId).collection("items").add({
    type,
    title,
    message,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    read: false,
  });
  functions.logger.info(`Added notification for user ${userId}: ${type}`);
}

/**
 * Add a subscription history entry for a user
 */
async function addSubscriptionEntry(
  userId: string,
  type: string,
  amount: number,
  currency: string,
  details: string,
  planCode?: string
): Promise<void> {
  const entry = {
    id: `entry_${Date.now()}`,
    type,
    amount,
    currency,
    planCode: planCode || null,
    date: new Date().toISOString(),
    details,
  };

  await db
    .collection("subscriptions")
    .doc(userId)
    .set(
      {
        entries: admin.firestore.FieldValue.arrayUnion(entry),
      },
      { merge: true }
    );

  functions.logger.info(`Added subscription entry for user ${userId}: ${type}`);
}

/**
 * HTTP Cloud Function: Paystack Webhook Handler
 *
 * Receives webhook events from Paystack and updates user Pro status accordingly.
 *
 * Events handled:
 * - charge.success: Payment successful (activates Pro)
 * - subscription.create: Subscription activated
 * - subscription.not_renew: User cancelled (will expire at period end)
 * - subscription.disable: Subscription terminated (revokes Pro)
 * - invoice.payment_failed: Payment failed (notification only)
 */
export const onPaystackWebhook = functions.https.onRequest(async (req, res) => {
  // Only accept POST requests
  if (req.method !== "POST") {
    res.status(405).send("Method Not Allowed");
    return;
  }

  // Verify webhook signature
  const signature = req.headers["x-paystack-signature"] as string;
  const rawBody = JSON.stringify(req.body);

  if (!verifyPaystackSignature(rawBody, signature)) {
    functions.logger.error("Invalid Paystack webhook signature");
    res.status(401).send("Invalid signature");
    return;
  }

  const event = req.body;
  const eventType = event.event;
  const data = event.data;

  functions.logger.info(`Received Paystack webhook: ${eventType}`);
  functions.logger.info(`Webhook data:`, JSON.stringify(data));

  try {
    switch (eventType) {
      case "charge.success": {
        // Payment successful - this comes from subscription payments too
        const email = data.customer?.email;
        const customerCode = data.customer?.customer_code;
        // Try multiple paths for subscription code
        const subscriptionCode =
          data.subscription?.subscription_code || data.subscription_code || "";
        const planCode = data.plan?.plan_code;
        const planInterval = data.plan?.interval; // "monthly", "annually", etc.

        functions.logger.info(
          `charge.success - email: ${email}, subscriptionCode: ${subscriptionCode}, planCode: ${planCode}`
        );

        if (!email) {
          functions.logger.error("No email in charge.success event");
          break;
        }

        const userId = await findUserByEmail(email);
        if (userId) {
          const amount = data.amount || 0;
          const currency = data.currency || "NGN";

          // Determine plan type from interval
          const planType =
            planInterval === "annually" || planInterval === "yearly"
              ? "Yearly"
              : "Monthly";

          functions.logger.info(
            `Activating Pro for user ${userId} with subscriptionCode: ${subscriptionCode}`
          );

          await activateProSubscription(
            userId,
            customerCode || "",
            subscriptionCode,
            planCode || "",
            planType,
            amount / 100, // Convert from kobo/cents
            currency,
            data.subscription?.next_payment_date
          );

          // Add notification
          await addNotification(
            userId,
            "subscription_activated",
            "Pro Activated! 🎉",
            "Welcome to Velocity Pro! Enjoy all premium features."
          );

          // Add subscription history entry
          await addSubscriptionEntry(
            userId,
            "activated",
            amount / 100, // Paystack amounts are in kobo/cents
            currency,
            "Subscription activated",
            planCode
          );
        }
        break;
      }

      case "subscription.create": {
        // New subscription created
        const email = data.customer?.email;
        const customerCode = data.customer?.customer_code;
        const subscriptionCode = data.subscription_code || "";
        const planCode = data.plan?.plan_code;
        const planInterval = data.plan?.interval; // "monthly", "annually", etc.
        const nextPaymentDate = data.next_payment_date;

        functions.logger.info(
          `subscription.create - email: ${email}, subscriptionCode: ${subscriptionCode}, planCode: ${planCode}`
        );

        if (!email) {
          functions.logger.error("No email in subscription.create event");
          break;
        }

        const userId = await findUserByEmail(email);
        if (userId) {
          const amount = data.amount || 0;
          const currency = data.currency || "NGN";

          // Determine plan type from interval
          const planType =
            planInterval === "annually" || planInterval === "yearly"
              ? "Yearly"
              : "Monthly";

          await activateProSubscription(
            userId,
            customerCode || "",
            subscriptionCode || "",
            planCode || "",
            planType,
            amount / 100, // Convert from kobo/cents
            currency,
            nextPaymentDate
          );

          // Add notification
          await addNotification(
            userId,
            "subscription_created",
            "Subscription Started 🚀",
            `Your subscription is now active. Next billing: ${
              nextPaymentDate || "N/A"
            }`
          );

          // Add subscription history entry
          await addSubscriptionEntry(
            userId,
            "created",
            amount / 100,
            currency,
            "New subscription created",
            planCode
          );
        }
        break;
      }

      case "subscription.not_renew": {
        // User cancelled - will expire at period end
        const email = data.customer?.email;

        if (!email) {
          functions.logger.error("No email in subscription.not_renew event");
          break;
        }

        const userId = await findUserByEmail(email);
        const nextChargeDate = data.next_payment_date;

        if (userId) {
          // Mark as cancelled but don't revoke Pro yet (they paid until period end)
          await db
            .collection("users")
            .doc(userId)
            .set(
              {
                subscription: {
                  status: "cancelled",
                  cancelledAt: admin.firestore.FieldValue.serverTimestamp(),
                },
              },
              { merge: true }
            );

          // Add notification
          await addNotification(
            userId,
            "subscription_cancelled",
            "Subscription Cancelled",
            `Your Pro access will end on ${
              nextChargeDate || "the billing period end"
            }.`
          );

          // Add subscription history entry
          await addSubscriptionEntry(
            userId,
            "cancelled",
            0,
            "NGN",
            "Subscription cancelled by user"
          );

          functions.logger.info(`Subscription cancelled for user: ${userId}`);
        }
        break;
      }

      case "subscription.disable": {
        // Subscription terminated - revoke Pro immediately
        const email = data.customer?.email;

        if (!email) {
          functions.logger.error("No email in subscription.disable event");
          break;
        }

        const userId = await findUserByEmail(email);
        if (userId) {
          await revokeProSubscription(userId, "subscription_disabled");

          // Add notification
          await addNotification(
            userId,
            "subscription_expired",
            "Pro Access Ended",
            "Your subscription has expired. Upgrade again to continue using Pro features."
          );

          // Add subscription history entry
          await addSubscriptionEntry(
            userId,
            "expired",
            0,
            "NGN",
            "Subscription expired"
          );
        }
        break;
      }

      case "invoice.payment_failed": {
        // Payment failed - notify user
        const email = data.customer?.email;
        functions.logger.warn(`Payment failed for customer: ${email}`);

        if (email) {
          const userId = await findUserByEmail(email);
          if (userId) {
            // Add notification
            await addNotification(
              userId,
              "payment_failed",
              "Payment Failed ⚠️",
              "We couldn't charge your card. Please update your payment method to keep Pro access."
            );

            // Add subscription history entry
            await addSubscriptionEntry(
              userId,
              "payment_failed",
              0,
              "NGN",
              "Payment attempt failed"
            );
          }
        }
        break;
      }

      default:
        functions.logger.info(`Unhandled event type: ${eventType}`);
    }

    res.status(200).send("OK");
  } catch (error) {
    functions.logger.error("Error processing webhook:", error);
    res.status(500).send("Internal Server Error");
  }
});

/**
 * Scheduled Cloud Function: Check Subscription Expiry
 *
 * Runs daily to check for expired subscriptions and revoke Pro status.
 * This is a fallback in case webhooks are missed.
 */
export const checkSubscriptionExpiry = functions.pubsub
  .schedule("every 24 hours")
  .timeZone("UTC")
  .onRun(async () => {
    functions.logger.info("Running subscription expiry check...");

    try {
      // Get all Pro users with cancelled status
      const cancelledUsersSnapshot = await db
        .collection("users")
        .where("isPro", "==", true)
        .where("subscription.status", "==", "cancelled")
        .get();

      const now = new Date();
      let revokedCount = 0;

      for (const doc of cancelledUsersSnapshot.docs) {
        const userData = doc.data();
        const nextChargeDate = userData.subscription?.nextChargeDate;

        if (nextChargeDate) {
          const expiryDate = new Date(nextChargeDate);
          if (now > expiryDate) {
            // Subscription has expired
            await revokeProSubscription(doc.id, "subscription_expired");
            revokedCount++;
          }
        }
      }

      functions.logger.info(
        `Subscription expiry check complete. Revoked ${revokedCount} subscriptions.`
      );
      return null;
    } catch (error) {
      functions.logger.error("Error in subscription expiry check:", error);
      return null;
    }
  });

/**
 * Callable function to manually verify subscription status
 * Can be called from Flutter app to force-check status
 */
export const verifySubscription = functions.https.onCall(
  async (data, context) => {
    // Require authentication
    if (!context.auth) {
      throw new functions.https.HttpsError(
        "unauthenticated",
        "Must be logged in"
      );
    }

    const userId = context.auth.uid;

    try {
      const userDoc = await db.collection("users").doc(userId).get();
      const userData = userDoc.data();

      if (!userData) {
        return { isPro: false, status: "no_user" };
      }

      return {
        isPro: userData.isPro || false,
        status: userData.subscription?.status || "none",
        nextChargeDate: userData.subscription?.nextChargeDate || null,
      };
    } catch (error) {
      functions.logger.error("Error verifying subscription:", error);
      throw new functions.https.HttpsError(
        "internal",
        "Error verifying subscription"
      );
    }
  }
);

/**
 * Callable function to cancel a user's subscription
 * Calls Paystack API to disable the subscription
 */
export const cancelSubscription = functions.https.onCall(
  async (data, context) => {
    // Require authentication
    if (!context.auth) {
      throw new functions.https.HttpsError(
        "unauthenticated",
        "Must be logged in"
      );
    }

    const userId = data.userId || context.auth.uid;

    try {
      // Get subscription from subscriptions collection
      const subscriptionDoc = await db
        .collection("subscriptions")
        .doc(userId)
        .get();
      const subscriptionData = subscriptionDoc.data();

      if (!subscriptionData) {
        throw new functions.https.HttpsError(
          "not-found",
          "No subscription found"
        );
      }

      const subscriptionCode = subscriptionData.paystackSubscriptionCode;

      if (!subscriptionCode) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "No Paystack subscription code found"
        );
      }

      // Call Paystack API to disable subscription
      const response = await fetch(
        `https://api.paystack.co/subscription/disable`,
        {
          method: "POST",
          headers: {
            Authorization: `Bearer ${PAYSTACK_SECRET_KEY}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            code: subscriptionCode,
            token: subscriptionData.emailToken || subscriptionCode, // Use subscription code as fallback
          }),
        }
      );

      const result = await response.json();

      if (!response.ok) {
        functions.logger.error("Paystack cancel error:", result);
        throw new functions.https.HttpsError(
          "internal",
          result.message || "Failed to cancel subscription with Paystack"
        );
      }

      // Update subscription status in Firestore
      await db.collection("subscriptions").doc(userId).set(
        {
          status: "cancelled",
          cancelledAt: admin.firestore.FieldValue.serverTimestamp(),
          cancellationReason: "user_requested",
        },
        { merge: true }
      );

      // Update user's isPro status
      await db.collection("users").doc(userId).set(
        {
          isPro: false,
        },
        { merge: true }
      );

      // Add notification
      await db.collection("notifications").doc(userId).collection("items").add({
        type: "subscription_cancelled",
        title: "Subscription Cancelled",
        message:
          "Your Pro subscription has been cancelled. You can resubscribe anytime.",
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        read: false,
      });

      // Add subscription history entry
      await db
        .collection("subscriptions")
        .doc(userId)
        .set(
          {
            entries: admin.firestore.FieldValue.arrayUnion({
              id: `entry_${Date.now()}`,
              type: "cancelled",
              date: new Date().toISOString(),
              details: "Subscription cancelled by user",
            }),
          },
          { merge: true }
        );

      functions.logger.info(`Subscription cancelled for user: ${userId}`);

      return { success: true, message: "Subscription cancelled successfully" };
    } catch (error) {
      functions.logger.error("Error cancelling subscription:", error);
      if (error instanceof functions.https.HttpsError) {
        throw error;
      }
      throw new functions.https.HttpsError(
        "internal",
        "Error cancelling subscription"
      );
    }
  }
);
