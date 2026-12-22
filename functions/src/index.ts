/**
 * Firebase Cloud Functions for Velocity Pro subscription management
 *
 * This module exports all Cloud Functions:
 * - onFlutterwaveWebhook: HTTP endpoint to receive Flutterwave webhook events
 * - checkSubscriptionExpiry: Scheduled function to revoke expired subscriptions
 */

import * as functions from "firebase-functions";
import * as admin from "firebase-admin";
import * as crypto from "crypto";

// Initialize Firebase Admin
admin.initializeApp();
const db = admin.firestore();

// Get Flutterwave secret key from environment config
const FLUTTERWAVE_SECRET_KEY =
  functions.config().flutterwave?.secret_key ||
  process.env.FLUTTERWAVE_SECRET_KEY ||
  "";

/**
 * Verifies the Flutterwave webhook signature
 * Flutterwave uses HMAC SHA256 with the secret key
 */
function verifyFlutterwaveSignature(
  payload: string,
  signature: string
): boolean {
  if (!FLUTTERWAVE_SECRET_KEY) {
    functions.logger.error("Flutterwave secret key not configured!");
    return false;
  }

  const hash = crypto
    .createHmac("sha256", FLUTTERWAVE_SECRET_KEY)
    .update(payload)
    .digest("hex");

  return hash === signature;
}

/**
 * Find user by email in Firestore
 * Searches both lowercase email field and original email field
 */
async function findUserByEmail(email: string): Promise<string | null> {
  const emailLower = email.toLowerCase();
  functions.logger.info(
    `findUserByEmail called with: "${email}", normalized to: "${emailLower}"`
  );

  // First try searching by emailLower field (normalized)
  functions.logger.info(`Querying users where emailLower == "${emailLower}"`);
  let usersSnapshot = await db
    .collection("users")
    .where("emailLower", "==", emailLower)
    .limit(1)
    .get();
  functions.logger.info(
    `emailLower query result: ${usersSnapshot.size} docs found`
  );

  // Fallback: search by regular email field (case-insensitive won't work, so try exact match)
  if (usersSnapshot.empty) {
    functions.logger.info(`Querying users where email == "${emailLower}"`);
    usersSnapshot = await db
      .collection("users")
      .where("email", "==", emailLower)
      .limit(1)
      .get();
    functions.logger.info(
      `email (lower) query result: ${usersSnapshot.size} docs found`
    );
  }

  // Second fallback: search by original email (in case stored with different casing)
  if (usersSnapshot.empty) {
    functions.logger.info(`Querying users where email == "${email}"`);
    usersSnapshot = await db
      .collection("users")
      .where("email", "==", email)
      .limit(1)
      .get();
    functions.logger.info(
      `email (original) query result: ${usersSnapshot.size} docs found`
    );
  }

  if (usersSnapshot.empty) {
    functions.logger.warn(
      `No user found with email: ${email} (tried: ${emailLower})`
    );
    return null;
  }

  functions.logger.info(
    `Found user ${usersSnapshot.docs[0].id} for email: ${email}`
  );
  return usersSnapshot.docs[0].id;
}

/**
 * Activate Pro subscription for a user
 * Stores subscription data in subscriptions/{userId}, only sets isPro on user doc
 */
async function activateProSubscription(
  userId: string,
  customerId: string,
  subscriptionId: string,
  planId: string,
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
        flutterwaveCustomerId: customerId,
        flutterwaveSubscriptionId: subscriptionId,
        planId: planId,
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
  planId?: string
): Promise<void> {
  const entry = {
    id: `entry_${Date.now()}`,
    type,
    amount,
    currency,
    planId: planId || null,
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
 * HTTP Cloud Function: Flutterwave Webhook Handler
 *
 * Receives webhook events from Flutterwave and updates user Pro status accordingly.
 *
 * Events handled:
 * - charge.completed: Payment successful (activates Pro)
 * - subscription.create: Subscription activated
 * - subscription.cancelled: Subscription cancelled by user
 * - transfer.completed: Transfer completed (for payouts)
 */
export const onFlutterwaveWebhook = functions.https.onRequest(
  async (req, res) => {
    // Only accept POST requests
    if (req.method !== "POST") {
      res.status(405).send("Method Not Allowed");
      return;
    }

    // Verify webhook signature
    const signature = req.headers["verif-hash"] as string;
    const secretHash =
      process.env.FLUTTERWAVE_WEBHOOK_SECRET || FLUTTERWAVE_SECRET_KEY;

    // Flutterwave sends a secret hash header for verification
    if (signature !== secretHash) {
      // Try HMAC verification as fallback
      const rawBody = JSON.stringify(req.body);
      if (!verifyFlutterwaveSignature(rawBody, signature || "")) {
        functions.logger.error("Invalid Flutterwave webhook signature");
        res.status(401).send("Invalid signature");
        return;
      }
    }

    const event = req.body;
    const eventType = event.event;
    const data = event.data;

    functions.logger.info(`Received Flutterwave webhook: ${eventType}`);
    functions.logger.info(`Webhook data:`, JSON.stringify(data));

    try {
      switch (eventType) {
        case "charge.completed": {
          // Payment successful
          functions.logger.info(
            `Full charge.completed data:`,
            JSON.stringify(data)
          );

          const email = data.customer?.email;
          const customerId = data.customer?.id?.toString() || "";
          const txRef = data.tx_ref || "";
          const planId = data.payment_plan?.toString() || "";
          const flwRef = data.flw_ref || "";
          const status = data.status;

          functions.logger.info(
            `charge.completed - email: ${email}, planId: ${planId}, txRef: ${txRef}, status: ${status}`
          );

          // Only process if status is successful (Flutterwave uses "successful" or "success")
          if (status !== "successful" && status !== "success") {
            functions.logger.info(`Payment not successful, status: ${status}`);
            break;
          }

          // Try to extract userId from tx_ref first (format: velocity_userId_timestamp)
          // This is more reliable than email matching
          let userId: string | null = null;
          const txRefParts = txRef.split("_");
          if (txRefParts.length >= 3 && txRefParts[0] === "velocity") {
            // Extract userId from tx_ref (e.g., "velocity_99729081_1765259660709")
            const extractedUserId = txRefParts[1];
            functions.logger.info(
              `Extracted userId from tx_ref: ${extractedUserId}`
            );

            // Verify this user exists in Firestore
            const userDoc = await db
              .collection("users")
              .doc(extractedUserId)
              .get();
            if (userDoc.exists) {
              userId = extractedUserId;
              functions.logger.info(`Found user by tx_ref userId: ${userId}`);
            } else {
              functions.logger.warn(
                `User ${extractedUserId} from tx_ref not found in Firestore`
              );
            }
          }

          // Fallback to email lookup if userId not extracted from tx_ref
          if (!userId && email) {
            functions.logger.info(`Looking up user by email: ${email}`);
            userId = await findUserByEmail(email);
            functions.logger.info(`User lookup by email result: ${userId}`);
          }

          if (!userId) {
            functions.logger.error(
              `No email in charge.completed event and could not extract userId from tx_ref`
            );
            functions.logger.error(
              `Customer object: ${JSON.stringify(
                data.customer
              )}, tx_ref: ${txRef}`
            );
            break;
          }

          if (userId) {
            const amount = data.amount || 0;
            const currency = data.currency || "NGN";

            // Determine plan type from plan ID
            // Monthly NGN: 227918, Monthly USD: 227919
            // Yearly NGN: 227922, Yearly USD: 227923
            let planType = "Monthly";
            if (planId === "227922" || planId === "227923") {
              planType = "Yearly";
            }

            functions.logger.info(
              `Activating Pro for user ${userId} with txRef: ${txRef}`
            );

            await activateProSubscription(
              userId,
              customerId,
              flwRef, // Use flw_ref as subscription identifier
              planId,
              planType,
              amount,
              currency,
              data.payment_plan_next_charge_date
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
              amount,
              currency,
              "Subscription activated",
              planId
            );
          } else {
            functions.logger.error(
              `CRITICAL: charge.completed received but no user found for email: ${email}. ` +
                `Payment ref: ${txRef}, amount: ${data.amount} ${data.currency}. ` +
                `User may have paid but Pro status not activated!`
            );
          }
          break;
        }

        case "subscription.create":
        case "subscription.created": {
          // New subscription created
          const email = data.customer?.email;
          const customerId = data.customer?.id?.toString() || "";
          const subscriptionId = data.id?.toString() || "";
          const planId = data.plan?.toString() || "";
          const nextPaymentDate = data.next_payment_date;

          functions.logger.info(
            `subscription.create - email: ${email}, subscriptionId: ${subscriptionId}, planId: ${planId}`
          );

          if (!email) {
            functions.logger.error("No email in subscription.create event");
            break;
          }

          const userId = await findUserByEmail(email);
          if (userId) {
            const amount = data.amount || 0;
            const currency = data.currency || "NGN";

            // Determine plan type
            let planType = "Monthly";
            if (planId === "227922" || planId === "227923") {
              planType = "Yearly";
            }

            await activateProSubscription(
              userId,
              customerId,
              subscriptionId,
              planId,
              planType,
              amount,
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
              amount,
              currency,
              "New subscription created",
              planId
            );
          }
          break;
        }

        case "subscription.cancelled": {
          // Subscription cancelled
          const email = data.customer?.email;

          if (!email) {
            functions.logger.error("No email in subscription.cancelled event");
            break;
          }

          const userId = await findUserByEmail(email);

          if (userId) {
            // Revoke Pro immediately
            await revokeProSubscription(userId, "subscription_cancelled");

            // Add notification
            await addNotification(
              userId,
              "subscription_cancelled",
              "Subscription Cancelled",
              "Your Pro subscription has been cancelled."
            );

            // Add subscription history entry
            await addSubscriptionEntry(
              userId,
              "cancelled",
              0,
              "NGN",
              "Subscription cancelled"
            );

            functions.logger.info(`Subscription cancelled for user: ${userId}`);
          }
          break;
        }

        case "charge.failed": {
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
  }
);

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
 * Calls Flutterwave API to cancel the subscription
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

    const userId = context.auth.uid;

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

      const subscriptionId = subscriptionData.flutterwaveSubscriptionId;

      if (!subscriptionId) {
        throw new functions.https.HttpsError(
          "failed-precondition",
          "No Flutterwave subscription ID found"
        );
      }

      // Call Flutterwave API to cancel subscription
      const response = await fetch(
        `https://api.flutterwave.com/v3/subscriptions/${subscriptionId}/cancel`,
        {
          method: "PUT",
          headers: {
            Authorization: `Bearer ${FLUTTERWAVE_SECRET_KEY}`,
            "Content-Type": "application/json",
          },
        }
      );

      const result = await response.json();

      if (!response.ok) {
        functions.logger.error("Flutterwave cancel error:", result);
        throw new functions.https.HttpsError(
          "internal",
          result.message || "Failed to cancel subscription with Flutterwave"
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

/**
 * Callable function: exchange a GitHub access token for a Firebase custom
 * token. The client then signs in to Firebase Auth with the custom token, so
 * Firestore security rules can rely on `request.auth.uid`.
 *
 * The Firebase uid is the GitHub numeric user id (same id the app has always
 * used for `users/{uid}` documents), so existing data stays addressable.
 *
 * The GitHub token is verified against the GitHub API - it is never trusted
 * as an identity claim on its own.
 */
export const githubSignIn = functions.https.onCall(async (data) => {
  const githubToken = data?.githubToken as string | undefined;
  if (!githubToken) {
    throw new functions.https.HttpsError(
      "invalid-argument",
      "githubToken is required"
    );
  }

  const githubResponse = await fetch("https://api.github.com/user", {
    headers: {
      Authorization: `Bearer ${githubToken}`,
      Accept: "application/vnd.github+json",
      "User-Agent": "Velocity-App",
    },
  });

  if (!githubResponse.ok) {
    functions.logger.warn(
      `githubSignIn: GitHub rejected token (${githubResponse.status})`
    );
    throw new functions.https.HttpsError(
      "unauthenticated",
      "Invalid GitHub token"
    );
  }

  const profile = (await githubResponse.json()) as { id?: number };
  if (!profile.id) {
    throw new functions.https.HttpsError(
      "unauthenticated",
      "GitHub profile has no id"
    );
  }

  const uid = String(profile.id);
  const customToken = await admin.auth().createCustomToken(uid);
  return { customToken, uid };
});

/**
 * Callable function: create a Flutterwave subscription checkout link.
 *
 * The Flutterwave secret key, plan IDs and prices stay on the server. The
 * client only says which billing period and currency it wants; the amount is
 * looked up here and never trusted from the client.
 */
export const createSubscriptionCheckout = functions.https.onCall(
  async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError(
        "unauthenticated",
        "Must be logged in"
      );
    }

    const userId = context.auth.uid;
    const isYearly = data?.isYearly === true;
    const isNigerian = data?.isNigerian !== false;

    if (!FLUTTERWAVE_SECRET_KEY) {
      throw new functions.https.HttpsError(
        "failed-precondition",
        "Flutterwave secret key is not configured"
      );
    }

    const planId = isYearly
      ? isNigerian
        ? process.env.FLUTTERWAVE_YEARLY_NGN_PLAN_ID
        : process.env.FLUTTERWAVE_YEARLY_USD_PLAN_ID
      : isNigerian
      ? process.env.FLUTTERWAVE_MONTHLY_NGN_PLAN_ID
      : process.env.FLUTTERWAVE_MONTHLY_USD_PLAN_ID;

    if (!planId) {
      throw new functions.https.HttpsError(
        "failed-precondition",
        "Flutterwave plan ID is not configured"
      );
    }

    const pricingDoc = await db.collection("settings").doc("pricing").get();
    const pricing = pricingDoc.data() || {};
    const price = isYearly
      ? isNigerian
        ? pricing.yearly_ngn_price
        : pricing.yearly_usd_price
      : isNigerian
      ? pricing.ngn_price
      : pricing.usd_price;

    if (!price) {
      throw new functions.https.HttpsError(
        "failed-precondition",
        "Price is not configured"
      );
    }

    const userDoc = await db.collection("users").doc(userId).get();
    const email = userDoc.data()?.email;
    if (!email) {
      throw new functions.https.HttpsError(
        "failed-precondition",
        "User email not found"
      );
    }

    const currency = isNigerian ? "NGN" : "USD";
    const txRef = `velocity_${userId}_${Date.now()}`;

    const response = await fetch("https://api.flutterwave.com/v3/payments", {
      method: "POST",
      headers: {
        Authorization: `Bearer ${FLUTTERWAVE_SECRET_KEY}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        tx_ref: txRef,
        amount: Number(price),
        currency,
        redirect_url: "https://velocity-landing.netlify.app/payment/callback",
        payment_plan: Number(planId),
        customer: { email },
        customizations: {
          title: `Velocity Pro ${isYearly ? "Yearly Plan" : "Monthly Plan"}`,
          description: isYearly ? "Yearly Pro Plan" : "Monthly Pro Plan",
        },
      }),
    });

    const result = await response.json();
    if (!response.ok || result.status !== "success") {
      functions.logger.error("Flutterwave checkout error:", result);
      throw new functions.https.HttpsError(
        "internal",
        result.message || "Failed to initialize subscription"
      );
    }

    return {
      authorization_url: result.data.link,
      reference: txRef,
    };
  }
);
