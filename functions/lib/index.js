"use strict";
/**
 * Firebase Cloud Functions for Velocity Pro subscription management
 *
 * This module exports all Cloud Functions:
 * - onFlutterwaveWebhook: HTTP endpoint to receive Flutterwave webhook events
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
exports.cancelSubscription = exports.verifySubscription = exports.checkSubscriptionExpiry = exports.onFlutterwaveWebhook = void 0;
const functions = __importStar(require("firebase-functions"));
const admin = __importStar(require("firebase-admin"));
const crypto = __importStar(require("crypto"));
// Initialize Firebase Admin
admin.initializeApp();
const db = admin.firestore();
// Get Flutterwave secret key from environment config
const FLUTTERWAVE_SECRET_KEY = ((_a = functions.config().flutterwave) === null || _a === void 0 ? void 0 : _a.secret_key) ||
    process.env.FLUTTERWAVE_SECRET_KEY ||
    "";
/**
 * Verifies the Flutterwave webhook signature
 * Flutterwave uses HMAC SHA256 with the secret key
 */
function verifyFlutterwaveSignature(payload, signature) {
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
async function findUserByEmail(email) {
    const emailLower = email.toLowerCase();
    functions.logger.info(`findUserByEmail called with: "${email}", normalized to: "${emailLower}"`);
    // First try searching by emailLower field (normalized)
    functions.logger.info(`Querying users where emailLower == "${emailLower}"`);
    let usersSnapshot = await db
        .collection("users")
        .where("emailLower", "==", emailLower)
        .limit(1)
        .get();
    functions.logger.info(`emailLower query result: ${usersSnapshot.size} docs found`);
    // Fallback: search by regular email field (case-insensitive won't work, so try exact match)
    if (usersSnapshot.empty) {
        functions.logger.info(`Querying users where email == "${emailLower}"`);
        usersSnapshot = await db
            .collection("users")
            .where("email", "==", emailLower)
            .limit(1)
            .get();
        functions.logger.info(`email (lower) query result: ${usersSnapshot.size} docs found`);
    }
    // Second fallback: search by original email (in case stored with different casing)
    if (usersSnapshot.empty) {
        functions.logger.info(`Querying users where email == "${email}"`);
        usersSnapshot = await db
            .collection("users")
            .where("email", "==", email)
            .limit(1)
            .get();
        functions.logger.info(`email (original) query result: ${usersSnapshot.size} docs found`);
    }
    if (usersSnapshot.empty) {
        functions.logger.warn(`No user found with email: ${email} (tried: ${emailLower})`);
        return null;
    }
    functions.logger.info(`Found user ${usersSnapshot.docs[0].id} for email: ${email}`);
    return usersSnapshot.docs[0].id;
}
/**
 * Activate Pro subscription for a user
 * Stores subscription data in subscriptions/{userId}, only sets isPro on user doc
 */
async function activateProSubscription(userId, customerId, subscriptionId, planId, planType, amount, currency, nextChargeDate) {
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
async function addSubscriptionEntry(userId, type, amount, currency, details, planId) {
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
        .set({
        entries: admin.firestore.FieldValue.arrayUnion(entry),
    }, { merge: true });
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
exports.onFlutterwaveWebhook = functions.https.onRequest(async (req, res) => {
    var _a, _b, _c, _d, _e, _f, _g, _h, _j, _k, _l;
    // Only accept POST requests
    if (req.method !== "POST") {
        res.status(405).send("Method Not Allowed");
        return;
    }
    // Verify webhook signature
    const signature = req.headers["verif-hash"];
    const secretHash = process.env.FLUTTERWAVE_WEBHOOK_SECRET || FLUTTERWAVE_SECRET_KEY;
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
                functions.logger.info(`Full charge.completed data:`, JSON.stringify(data));
                const email = (_a = data.customer) === null || _a === void 0 ? void 0 : _a.email;
                const customerId = ((_c = (_b = data.customer) === null || _b === void 0 ? void 0 : _b.id) === null || _c === void 0 ? void 0 : _c.toString()) || "";
                const txRef = data.tx_ref || "";
                const planId = ((_d = data.payment_plan) === null || _d === void 0 ? void 0 : _d.toString()) || "";
                const flwRef = data.flw_ref || "";
                const status = data.status;
                functions.logger.info(`charge.completed - email: ${email}, planId: ${planId}, txRef: ${txRef}, status: ${status}`);
                // Only process if status is successful (Flutterwave uses "successful" or "success")
                if (status !== "successful" && status !== "success") {
                    functions.logger.info(`Payment not successful, status: ${status}`);
                    break;
                }
                // Try to extract userId from tx_ref first (format: velocity_userId_timestamp)
                // This is more reliable than email matching
                let userId = null;
                const txRefParts = txRef.split("_");
                if (txRefParts.length >= 3 && txRefParts[0] === "velocity") {
                    // Extract userId from tx_ref (e.g., "velocity_99729081_1765259660709")
                    const extractedUserId = txRefParts[1];
                    functions.logger.info(`Extracted userId from tx_ref: ${extractedUserId}`);
                    // Verify this user exists in Firestore
                    const userDoc = await db
                        .collection("users")
                        .doc(extractedUserId)
                        .get();
                    if (userDoc.exists) {
                        userId = extractedUserId;
                        functions.logger.info(`Found user by tx_ref userId: ${userId}`);
                    }
                    else {
                        functions.logger.warn(`User ${extractedUserId} from tx_ref not found in Firestore`);
                    }
                }
                // Fallback to email lookup if userId not extracted from tx_ref
                if (!userId && email) {
                    functions.logger.info(`Looking up user by email: ${email}`);
                    userId = await findUserByEmail(email);
                    functions.logger.info(`User lookup by email result: ${userId}`);
                }
                if (!userId) {
                    functions.logger.error(`No email in charge.completed event and could not extract userId from tx_ref`);
                    functions.logger.error(`Customer object: ${JSON.stringify(data.customer)}, tx_ref: ${txRef}`);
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
                    functions.logger.info(`Activating Pro for user ${userId} with txRef: ${txRef}`);
                    await activateProSubscription(userId, customerId, flwRef, // Use flw_ref as subscription identifier
                    planId, planType, amount, currency, data.payment_plan_next_charge_date);
                    // Add notification
                    await addNotification(userId, "subscription_activated", "Pro Activated! 🎉", "Welcome to Velocity Pro! Enjoy all premium features.");
                    // Add subscription history entry
                    await addSubscriptionEntry(userId, "activated", amount, currency, "Subscription activated", planId);
                }
                else {
                    functions.logger.error(`CRITICAL: charge.completed received but no user found for email: ${email}. ` +
                        `Payment ref: ${txRef}, amount: ${data.amount} ${data.currency}. ` +
                        `User may have paid but Pro status not activated!`);
                }
                break;
            }
            case "subscription.create":
            case "subscription.created": {
                // New subscription created
                const email = (_e = data.customer) === null || _e === void 0 ? void 0 : _e.email;
                const customerId = ((_g = (_f = data.customer) === null || _f === void 0 ? void 0 : _f.id) === null || _g === void 0 ? void 0 : _g.toString()) || "";
                const subscriptionId = ((_h = data.id) === null || _h === void 0 ? void 0 : _h.toString()) || "";
                const planId = ((_j = data.plan) === null || _j === void 0 ? void 0 : _j.toString()) || "";
                const nextPaymentDate = data.next_payment_date;
                functions.logger.info(`subscription.create - email: ${email}, subscriptionId: ${subscriptionId}, planId: ${planId}`);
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
                    await activateProSubscription(userId, customerId, subscriptionId, planId, planType, amount, currency, nextPaymentDate);
                    // Add notification
                    await addNotification(userId, "subscription_created", "Subscription Started 🚀", `Your subscription is now active. Next billing: ${nextPaymentDate || "N/A"}`);
                    // Add subscription history entry
                    await addSubscriptionEntry(userId, "created", amount, currency, "New subscription created", planId);
                }
                break;
            }
            case "subscription.cancelled": {
                // Subscription cancelled
                const email = (_k = data.customer) === null || _k === void 0 ? void 0 : _k.email;
                if (!email) {
                    functions.logger.error("No email in subscription.cancelled event");
                    break;
                }
                const userId = await findUserByEmail(email);
                if (userId) {
                    // Revoke Pro immediately
                    await revokeProSubscription(userId, "subscription_cancelled");
                    // Add notification
                    await addNotification(userId, "subscription_cancelled", "Subscription Cancelled", "Your Pro subscription has been cancelled.");
                    // Add subscription history entry
                    await addSubscriptionEntry(userId, "cancelled", 0, "NGN", "Subscription cancelled");
                    functions.logger.info(`Subscription cancelled for user: ${userId}`);
                }
                break;
            }
            case "charge.failed": {
                // Payment failed - notify user
                const email = (_l = data.customer) === null || _l === void 0 ? void 0 : _l.email;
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
 * Calls Flutterwave API to cancel the subscription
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
        const subscriptionId = subscriptionData.flutterwaveSubscriptionId;
        if (!subscriptionId) {
            throw new functions.https.HttpsError("failed-precondition", "No Flutterwave subscription ID found");
        }
        // Call Flutterwave API to cancel subscription
        const response = await fetch(`https://api.flutterwave.com/v3/subscriptions/${subscriptionId}/cancel`, {
            method: "PUT",
            headers: {
                Authorization: `Bearer ${FLUTTERWAVE_SECRET_KEY}`,
                "Content-Type": "application/json",
            },
        });
        const result = await response.json();
        if (!response.ok) {
            functions.logger.error("Flutterwave cancel error:", result);
            throw new functions.https.HttpsError("internal", result.message || "Failed to cancel subscription with Flutterwave");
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