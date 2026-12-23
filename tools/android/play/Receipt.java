package com.acorn.billing;

import android.util.Base64;
import com.android.billingclient.api.Purchase;
import org.json.JSONException;
import org.json.JSONObject;

import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.KeyFactory;
import java.security.Signature;
import java.security.spec.X509EncodedKeySpec;

/** The Play app's PUBLIC licensing key, supplied by the Play build only. */
final class Receipt {
    private static final String PUBLIC_KEY = "@PLAY_LICENSE_KEY@";
    static boolean configured() { return !PUBLIC_KEY.isEmpty(); }

    static boolean valid(String data, String signature, String applicationId) {
        if (!configured() || data.isEmpty() || signature.isEmpty()) return false;
        try {
            // Play signs the original receipt bytes, not a re-serialized JSON object.
            Signature verifier = Signature.getInstance("SHA1withRSA");
            verifier.initVerify(KeyFactory.getInstance("RSA").generatePublic(
                    new X509EncodedKeySpec(Base64.decode(PUBLIC_KEY, Base64.DEFAULT))));
            verifier.update(data.getBytes(StandardCharsets.UTF_8));
            if (!verifier.verify(Base64.decode(signature, Base64.DEFAULT))) return false;
            Purchase purchase = new Purchase(data, signature);
            // The signed JSON encodes completed as 0, unlike the BillingClient enum.
            if (new JSONObject(data).optInt("purchaseState", -1) != 0
                    || purchase.getPurchaseState() != Purchase.PurchaseState.PURCHASED
                    || purchase.isSuspended() || !applicationId.equals(purchase.getPackageName())
                    || purchase.getPurchaseToken().isEmpty()) return false;
            for (Purchase.Product product : purchase.getProductsList()) {
                if (AcornPlay.PRODUCT.equals(product.getProductId())) return true;
            }
        } catch (GeneralSecurityException | JSONException | IllegalArgumentException ignored) {
            // Never log receipts or tokens.
        }
        return false;
    }

    private Receipt() {}
}
