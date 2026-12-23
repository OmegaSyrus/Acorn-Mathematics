package com.acorn.billing;

import android.app.Activity;
import android.content.SharedPreferences;
import android.os.Handler;
import android.os.Looper;

import com.android.billingclient.api.*;
import com.android.billingclient.api.BillingClient.BillingResponseCode;
import com.android.billingclient.api.ProductDetails.OneTimePurchaseOfferDetails;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.Collections;
import java.util.List;
import java.util.Set;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** The dedicated verifier receives only a purchase token. No family or child identifiers. */
public final class AcornPlay extends GodotPlugin implements PurchasesUpdatedListener {
    static final String PRODUCT = "acorn_arithmetic_full";
    private static final SignalInfo UPDATE = new SignalInfo("store_updated", String.class, String.class);
    private final Handler main = new Handler(Looper.getMainLooper());
    private final ExecutorService verifier = Executors.newSingleThreadExecutor();
    private BillingClient client;
    private SharedPreferences prefs;
    private volatile boolean owned;
    private boolean disposed, connecting, checkingOffer, checkout, acknowledging;
    private int request, retries;
    private String price = "";
    private String state = "checking";

    public AcornPlay(Godot godot) { super(godot); }
    @Override public String getPluginName() { return "AcornPlay"; }
    @Override public Set<SignalInfo> getPluginSignals() { return Collections.singleton(UPDATE); }

    @UsedByGodot public boolean owns() { return owned; }
    @UsedByGodot public void refresh() { main.post(() -> { retries = 0; sync(); }); }

    @UsedByGodot public void leave() {
        main.post(() -> {
            if (checkingOffer) {
                ++request;
                publish("cancelled");
            }
        });
    }

    @UsedByGodot public void purchase(String displayedPrice) {
        main.post(() -> {
            if (disposed || checkout || owned || acknowledging || connecting) return;
            if (!hasOffer() || price.isEmpty() || !price.equals(displayedPrice)
                    || client == null || !client.isReady()) {
                sync();
                return;
            }
            // Never launch a stale offer. A changed price requires another parent tap.
            checkingOffer = true;
            publish("checking");
            details(beginRequest(), displayedPrice);
        });
    }

    private boolean hasOffer() {
        return "available".equals(state) || "cancelled".equals(state);
    }

    // Don't leave a parent waiting indefinitely for a disconnected store.
    // Never time out a native sheet while the parent is making a decision.
    private int beginRequest() {
        int id = ++request;
        main.postDelayed(() -> {
            if (disposed || id != request || checkout) return;
            if ("checking".equals(state) || "verifying".equals(state) || acknowledging) {
                ++request;
                connecting = acknowledging = false;
                publish("confirming".equals(state) ? "retry_ack" : "offline");
            }
        }, 45000);
        return id;
    }

    private void publish(String next) {
        if (disposed) return;
        state = next;
        if (!"checking".equals(next)) checkingOffer = false;
        emitSignal(UPDATE, state, hasOffer() ? price : "");
    }

    private void sync() {
        if (disposed || connecting || acknowledging || checkout) return;
        checkingOffer = false;
        Activity activity = getActivity();
        if (activity == null) { publish("offline"); return; }
        if (!Receipt.configured() || !Verifier.configured()) { publish("unconfigured"); return; }
        if (prefs == null) {
            prefs = activity.getSharedPreferences("acorn.play", Activity.MODE_PRIVATE);
            owned = Receipt.valid(prefs.getString("receipt", ""), prefs.getString("signature", ""),
                    activity.getPackageName());
        }
        price = "";
        publish("checking");
        int id = beginRequest();
        if (client != null && client.isReady()) { query(id); return; }
        if (client != null) client.endConnection();
        connecting = true;
        client = BillingClient.newBuilder(activity)
                .setListener(this)
                .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
                .enableAutoServiceReconnection()
                .build();
        client.startConnection(new BillingClientStateListener() {
            @Override public void onBillingSetupFinished(BillingResult result) {
                main.post(() -> {
                    if (disposed || id != request) return;
                    connecting = false;
                    if (ok(result)) query(id);
                    else publish("offline");
                });
            }
            @Override public void onBillingServiceDisconnected() {
                main.post(() -> {
                    if (disposed || !connecting || id != request) return;
                    connecting = false;
                    ++request;
                    publish("offline");
                });
            }
        });
    }

    private static boolean ok(BillingResult result) {
        return result.getResponseCode() == BillingResponseCode.OK;
    }

    private void query(int id) {
        QueryPurchasesParams params = QueryPurchasesParams.newBuilder()
                .setProductType(BillingClient.ProductType.INAPP).build();
        client.queryPurchasesAsync(params, (result, purchases) -> main.post(() -> {
            if (disposed || id != request) return;
            if (!ok(result)) { publish("offline"); return; }
            reconcile(purchases, true);
        }));
    }

    private void reconcile(List<Purchase> purchases, boolean inventory) {
        boolean pending = false;
        for (Purchase p : purchases) {
            if (!matches(p)) continue;
            if (p.getPurchaseState() == Purchase.PurchaseState.PENDING) pending = true;
            if (p.getPurchaseState() == Purchase.PurchaseState.PURCHASED && !p.isSuspended()) {
                verify(p);
                return;
            }
        }
        // A purchase callback can be partial. Only the complete, successful
        // inventory response can remove previously verified access.
        if (inventory && owned) {
            owned = false;
            prefs.edit().clear().apply();
            publish("checking");
        }
        if (pending && !owned) publish("pending");
        else if (inventory) details(request, "");
        else sync();
    }

    private boolean matches(Purchase p) {
        for (Purchase.Product product : p.getProductsList()) {
            if (PRODUCT.equals(product.getProductId())) return true;
        }
        return false;
    }

    private void details(int id, String confirmedPrice) {
        QueryProductDetailsParams.Product item = QueryProductDetailsParams.Product.newBuilder()
                .setProductId(PRODUCT).setProductType(BillingClient.ProductType.INAPP).build();
        client.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder()
                .setProductList(Collections.singletonList(item)).build(), (result, response) -> main.post(() -> {
            if (disposed || id != request) return;
            if (!ok(result)) { publish("offline"); return; }
            for (ProductDetails product : response.getProductDetailsList()) {
                if (!PRODUCT.equals(product.getProductId())) continue;
                OneTimePurchaseOfferDetails offer = product.getOneTimePurchaseOfferDetails();
                if (offer == null || offer.getRentalDetails() != null || offer.getPreorderDetails() != null) continue;
                price = offer.getFormattedPrice();
                if (price.isEmpty()) break;
                if (!price.equals(confirmedPrice)) { publish("available"); return; }
                Activity activity = getActivity();
                if (activity == null || !activity.hasWindowFocus()) { publish("cancelled"); return; }
                BillingFlowParams.ProductDetailsParams.Builder params =
                        BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(product);
                String token = offer.getOfferToken();
                if (token != null && !token.isEmpty()) params.setOfferToken(token);
                checkout = true;
                publish("checkout");
                BillingResult started = client.launchBillingFlow(activity, BillingFlowParams.newBuilder()
                        .setProductDetailsParamsList(Collections.singletonList(params.build())).build());
                if (!ok(started)) finishCheckout(started, null);
                return;
            }
            publish("unavailable");
        }));
    }

    @Override public void onPurchasesUpdated(BillingResult result, List<Purchase> purchases) {
        main.post(() -> finishCheckout(result, purchases));
    }

    private void finishCheckout(BillingResult result, List<Purchase> purchases) {
        if (disposed) return;
        boolean wasOpen = checkout;
        checkout = false;
        if (acknowledging || connecting) return;
        if (result.getResponseCode() == BillingResponseCode.USER_CANCELED) {
            if (wasOpen) publish("cancelled");
            return;
        }
        if (ok(result) && purchases != null && !purchases.isEmpty()) {
            ++request;
            reconcile(purchases, false);
        } else if (ok(result) || result.getResponseCode() == BillingResponseCode.ITEM_ALREADY_OWNED) {
            sync();
        } else if (wasOpen) publish("failed");
    }

    private void verify(Purchase p) {
        Activity activity = getActivity();
        if (activity == null || !Receipt.valid(p.getOriginalJson(), p.getSignature(), activity.getPackageName())) {
            publish("unverified");
            return;
        }
        int id = beginRequest();
        publish("verifying");
        verifier.execute(() -> {
            String result = Verifier.check(p.getPurchaseToken());
            main.post(() -> {
                if (disposed || id != request) return;
                switch (result) {
                    case "owned": grant(p); break;
                    case "revoked":
                        owned = false;
                        prefs.edit().clear().apply();
                        publish("revoked");
                        break;
                    case "pending": publish("pending"); break;
                    case "offline":
                        publish("offline");
                        if (!p.isAcknowledged()) retryLater(id);
                        break;
                    default: publish("unverified");
                }
            });
        });
    }

    private void retryLater(int id) {
        if (retries >= 3) return;
        long delay = 15000L << retries++;
        main.postDelayed(() -> {
            if (!disposed && id == request) sync();
        }, delay);
    }

    private void grant(Purchase p) {
        prefs.edit().putString("receipt", p.getOriginalJson()).putString("signature", p.getSignature()).apply();
        owned = true;
        if (p.isAcknowledged()) { publish("owned"); return; }
        acknowledging = true;
        publish("confirming");
        int id = beginRequest();
        client.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder()
                .setPurchaseToken(p.getPurchaseToken()).build(), result -> main.post(() -> {
            if (disposed || id != request) return;
            acknowledging = false;
            publish(ok(result) ? "owned" : "retry_ack");
            if (!ok(result)) retryLater(id);
        }));
    }

    @Override public void onMainResume() {
        // An interrupted Play overlay may never have delivered its callback.
        if (client == null) return;
        if (checkout) {
            main.postDelayed(() -> {
                if (checkout && !disposed) {
                    checkout = false;
                    sync();
                }
            }, 1500);
        } else sync();
    }

    @Override public void onMainDestroy() {
        disposed = true;
        verifier.shutdownNow();
        main.removeCallbacksAndMessages(null);
        if (client != null) client.endConnection();
    }
}
