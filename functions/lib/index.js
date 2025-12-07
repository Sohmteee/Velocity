"use strict";
/**
 * Firebase Cloud Functions for Velocity Pro subscription management
 *
 * This module exports all Cloud Functions:
 * - onPaystackWebhook: HTTP endpoint to receive Paystack webhook events
 * - checkSubscriptionExpiry: Scheduled function to revoke expired subscriptions
 */
var __createBinding = (this && this.__createBinding) || (Object.create ? (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    var desc = Object.getOwnPropertyDescriptor(m, k);
    if (!desc || ("get" in desc ? !m.__esModule : desc.writable || desc.configurable)) {
      desc = { enumerable: true, get: function() { return m[k]; } };
    }
    Object.defineProperty(o, k2, desc);
}) : (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    o[k2] = m[k];
}));
var __setModuleDefault = (this && this.__setModuleDefault) || (Object.create ? (function(o, v) {
    Object.defineProperty(o, "default", { enumerable: true, value: v });
}) : function(o, v) {
    o["default"] = v;
});
var __importStar = (this && this.__importStar) || (function () {
    var ownKeys = function(o) {
        ownKeys = Object.getOwnPropertyNames || function (o) {
            var ar = [];
            for (var k in o) if (Object.prototype.hasOwnProperty.call(o, k)) ar[ar.length] = k;
            return ar;
        };
        return ownKeys(o);
    };
    return function (mod) {
        if (mod && mod.__esModule) return mod;
        var result = {};
        if (mod != null) for (var k = ownKeys(mod), i = 0; i < k.length; i++) if (k[i] !== "default") __createBinding(result, mod, k[i]);
        __setModuleDefault(result, mod);
        return result;
    };
})();
var _a;
Object.defineProperty(exports, "__esModule", { value: true });
exports.cancelSubscription = exports.verifySubscription = exports.checkSubscriptionExpiry = exports.onPaystackWebhook = void 0;
const functions = __importStar(require("firebase-functions"));
const admin = __importStar(require("firebase-admin"));
const crypto = __importStar(require("crypto"));
// Initialize Firebase Admin
admin.initializeApp();
const db = admin.firestore();
// Get Paystack secret key from environment config
const PAYSTACK_SECRET_KEY = ((_a = functions.config().paystack) === null || _a === void 0 ? void 0 : _a.secret_key) ||
    process.env.PAYSTACK_SECRET_KEY ||
    "";
/**
 * Verifies the Paystack webhook signature
 */
function verifyPaystackSignature(payload, signature) {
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
async function findUserByEmail(email) {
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
async function activateProSubscription(userId, customerCode, subscriptionCode, planCode, planType, amount, currency, nextChargeDate) {
    // Update user doc - ONLY isPro flag
    await db.collection("users").doc(userId).set({
        isPro: true,
    }, { merge: true });
    // Store full subscription data in subscriptions collection
    await db
        .collection("subscriptions")
        .doc(userId)
        .set({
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
    }, { merge: true });
    functions.logger.info(`Activated Pro subscription for user: ${userId}`);
}
/**
 * Revoke Pro subscription for a user
 */
async function revokeProSubscription(userId, reason) {
    // Update user doc - ONLY isPro flag
    await db.collection("users").doc(userId).set({
        isPro: false,
    }, { merge: true });
    // Update subscription status in subscriptions collection
    await db.collection("subscriptions").doc(userId).set({
        status: "expired",
        cancelledAt: admin.firestore.FieldValue.serverTimestamp(),
        cancellationReason: reason,
    }, { merge: true });
    functions.logger.info(`Revoked Pro subscription for user: ${userId}, reason: ${reason}`);
}
/**
 * Add an in-app notification for a user
 */
async function addNotification(userId, type, title, message) {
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
async function addSubscriptionEntry(userId, type, amount, currency, details, planCode) {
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
        .set({
        entries: admin.firestore.FieldValue.arrayUnion(entry),
    }, { merge: true });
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
exports.onPaystackWebhook = functions.https.onRequest(async (req, res) => {
    var _a, _b, _c, _d, _e, _f, _g, _h, _j, _k, _l, _m, _o;
    // Only accept POST requests
    if (req.method !== "POST") {
        res.status(405).send("Method Not Allowed");
        return;
    }
    // Verify webhook signature
    const signature = req.headers["x-paystack-signature"];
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
                const email = (_a = data.customer) === null || _a === void 0 ? void 0 : _a.email;
                const customerCode = (_b = data.customer) === null || _b === void 0 ? void 0 : _b.customer_code;
                // Try multiple paths for subscription code
                const subscriptionCode = ((_c = data.subscription) === null || _c === void 0 ? void 0 : _c.subscription_code) || data.subscription_code || "";
                const planCode = (_d = data.plan) === null || _d === void 0 ? void 0 : _d.plan_code;
                const planInterval = (_e = data.plan) === null || _e === void 0 ? void 0 : _e.interval; // "monthly", "annually", etc.
                functions.logger.info(`charge.success - email: ${email}, subscriptionCode: ${subscriptionCode}, planCode: ${planCode}`);
                if (!email) {
                    functions.logger.error("No email in charge.success event");
                    break;
                }
                const userId = await findUserByEmail(email);
                if (userId) {
                    const amount = data.amount || 0;
                    const currency = data.currency || "NGN";
                    // Determine plan type from interval
                    const planType = planInterval === "annually" || planInterval === "yearly"
                        ? "Yearly"
                        : "Monthly";
                    functions.logger.info(`Activating Pro for user ${userId} with subscriptionCode: ${subscriptionCode}`);
                    await activateProSubscription(userId, customerCode || "", subscriptionCode, planCode || "", planType, amount / 100, // Convert from kobo/cents
                    currency, (_f = data.subscription) === null || _f === void 0 ? void 0 : _f.next_payment_date);
                    // Add notification
                    await addNotification(userId, "subscription_activated", "Pro Activated! 🎉", "Welcome to Velocity Pro! Enjoy all premium features.");
                    // Add subscription history entry
                    await addSubscriptionEntry(userId, "activated", amount / 100, // Paystack amounts are in kobo/cents
                    currency, "Subscription activated", planCode);
                }
                break;
            }
            case "subscription.create": {
                // New subscription created
                const email = (_g = data.customer) === null || _g === void 0 ? void 0 : _g.email;
                const customerCode = (_h = data.customer) === null || _h === void 0 ? void 0 : _h.customer_code;
                const subscriptionCode = data.subscription_code || "";
                const planCode = (_j = data.plan) === null || _j === void 0 ? void 0 : _j.plan_code;
                const planInterval = (_k = data.plan) === null || _k === void 0 ? void 0 : _k.interval; // "monthly", "annually", etc.
                const nextPaymentDate = data.next_payment_date;
                functions.logger.info(`subscription.create - email: ${email}, subscriptionCode: ${subscriptionCode}, planCode: ${planCode}`);
                if (!email) {
                    functions.logger.error("No email in subscription.create event");
                    break;
                }
                const userId = await findUserByEmail(email);
                if (userId) {
                    const amount = data.amount || 0;
                    const currency = data.currency || "NGN";
                    // Determine plan type from interval
                    const planType = planInterval === "annually" || planInterval === "yearly"
                        ? "Yearly"
                        : "Monthly";
                    await activateProSubscription(userId, customerCode || "", subscriptionCode || "", planCode || "", planType, amount / 100, // Convert from kobo/cents
                    currency, nextPaymentDate);
                    // Add notification
                    await addNotification(userId, "subscription_created", "Subscription Started 🚀", `Your subscription is now active. Next billing: ${nextPaymentDate || "N/A"}`);
                    // Add subscription history entry
                    await addSubscriptionEntry(userId, "created", amount / 100, currency, "New subscription created", planCode);
                }
                break;
            }
            case "subscription.not_renew": {
                // User cancelled - will expire at period end
                const email = (_l = data.customer) === null || _l === void 0 ? void 0 : _l.email;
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
                        .set({
                        subscription: {
                            status: "cancelled",
                            cancelledAt: admin.firestore.FieldValue.serverTimestamp(),
                        },
                    }, { merge: true });
                    // Add notification
                    await addNotification(userId, "subscription_cancelled", "Subscription Cancelled", `Your Pro access will end on ${nextChargeDate || "the billing period end"}.`);
                    // Add subscription history entry
                    await addSubscriptionEntry(userId, "cancelled", 0, "NGN", "Subscription cancelled by user");
                    functions.logger.info(`Subscription cancelled for user: ${userId}`);
                }
                break;
            }
            case "subscription.disable": {
                // Subscription terminated - revoke Pro immediately
                const email = (_m = data.customer) === null || _m === void 0 ? void 0 : _m.email;
                if (!email) {
                    functions.logger.error("No email in subscription.disable event");
                    break;
                }
                const userId = await findUserByEmail(email);
                if (userId) {
                    await revokeProSubscription(userId, "subscription_disabled");
                    // Add notification
                    await addNotification(userId, "subscription_expired", "Pro Access Ended", "Your subscription has expired. Upgrade again to continue using Pro features.");
                    // Add subscription history entry
                    await addSubscriptionEntry(userId, "expired", 0, "NGN", "Subscription expired");
                }
                break;
            }
            case "invoice.payment_failed": {
                // Payment failed - notify user
                const email = (_o = data.customer) === null || _o === void 0 ? void 0 : _o.email;
                functions.logger.warn(`Payment failed for customer: ${email}`);
                if (email) {
                    const userId = await findUserByEmail(email);
                    if (userId) {
                        // Add notification
                        await addNotification(userId, "payment_failed", "Payment Failed ⚠️", "We couldn't charge your card. Please update your payment method to keep Pro access.");
                        // Add subscription history entry
                        await addSubscriptionEntry(userId, "payment_failed", 0, "NGN", "Payment attempt failed");
                    }
                }
                break;
            }
            default:
                functions.logger.info(`Unhandled event type: ${eventType}`);
        }
        res.status(200).send("OK");
    }
    catch (error) {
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
exports.checkSubscriptionExpiry = functions.pubsub
    .schedule("every 24 hours")
    .timeZone("UTC")
    .onRun(async () => {
    var _a;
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
            const nextChargeDate = (_a = userData.subscription) === null || _a === void 0 ? void 0 : _a.nextChargeDate;
            if (nextChargeDate) {
                const expiryDate = new Date(nextChargeDate);
                if (now > expiryDate) {
                    // Subscription has expired
                    await revokeProSubscription(doc.id, "subscription_expired");
                    revokedCount++;
                }
            }
        }
        functions.logger.info(`Subscription expiry check complete. Revoked ${revokedCount} subscriptions.`);
        return null;
    }
    catch (error) {
        functions.logger.error("Error in subscription expiry check:", error);
        return null;
    }
});
/**
 * Callable function to manually verify subscription status
 * Can be called from Flutter app to force-check status
 */
exports.verifySubscription = functions.https.onCall(async (data, context) => {
    var _a, _b;
    // Require authentication
    if (!context.auth) {
        throw new functions.https.HttpsError("unauthenticated", "Must be logged in");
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
            status: ((_a = userData.subscription) === null || _a === void 0 ? void 0 : _a.status) || "none",
            nextChargeDate: ((_b = userData.subscription) === null || _b === void 0 ? void 0 : _b.nextChargeDate) || null,
        };
    }
    catch (error) {
        functions.logger.error("Error verifying subscription:", error);
        throw new functions.https.HttpsError("internal", "Error verifying subscription");
    }
});
/**
 * Callable function to cancel a user's subscription
 * Calls Paystack API to disable the subscription
 */
exports.cancelSubscription = functions.https.onCall(async (data, context) => {
    // Require authentication
    if (!context.auth) {
        throw new functions.https.HttpsError("unauthenticated", "Must be logged in");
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
            throw new functions.https.HttpsError("not-found", "No subscription found");
        }
        const subscriptionCode = subscriptionData.paystackSubscriptionCode;
        if (!subscriptionCode) {
            throw new functions.https.HttpsError("failed-precondition", "No Paystack subscription code found");
        }
        // Call Paystack API to disable subscription
        const response = await fetch(`https://api.paystack.co/subscription/disable`, {
            method: "POST",
            headers: {
                Authorization: `Bearer ${PAYSTACK_SECRET_KEY}`,
                "Content-Type": "application/json",
            },
            body: JSON.stringify({
                code: subscriptionCode,
                token: subscriptionData.emailToken || subscriptionCode, // Use subscription code as fallback
            }),
        });
        const result = await response.json();
        if (!response.ok) {
            functions.logger.error("Paystack cancel error:", result);
            throw new functions.https.HttpsError("internal", result.message || "Failed to cancel subscription with Paystack");
        }
        // Update subscription status in Firestore
        await db.collection("subscriptions").doc(userId).set({
            status: "cancelled",
            cancelledAt: admin.firestore.FieldValue.serverTimestamp(),
            cancellationReason: "user_requested",
        }, { merge: true });
        // Update user's isPro status
        await db.collection("users").doc(userId).set({
            isPro: false,
        }, { merge: true });
        // Add notification
        await db.collection("notifications").doc(userId).collection("items").add({
            type: "subscription_cancelled",
            title: "Subscription Cancelled",
            message: "Your Pro subscription has been cancelled. You can resubscribe anytime.",
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
            read: false,
        });
        // Add subscription history entry
        await db
            .collection("subscriptions")
            .doc(userId)
            .set({
            entries: admin.firestore.FieldValue.arrayUnion({
                id: `entry_${Date.now()}`,
                type: "cancelled",
                date: new Date().toISOString(),
                details: "Subscription cancelled by user",
            }),
        }, { merge: true });
        functions.logger.info(`Subscription cancelled for user: ${userId}`);
        return { success: true, message: "Subscription cancelled successfully" };
    }
    catch (error) {
        functions.logger.error("Error cancelling subscription:", error);
        if (error instanceof functions.https.HttpsError) {
            throw error;
        }
        throw new functions.https.HttpsError("internal", "Error cancelling subscription");
    }
});
//# sourceMappingURL=index.js.map