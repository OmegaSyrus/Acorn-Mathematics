package com.acorn.billing;

import org.json.JSONObject;
import javax.net.ssl.HttpsURLConnection;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.URI;
import java.nio.charset.StandardCharsets;

/** Call only after local Play signature, package, product and state checks pass. */
final class Verifier {
    private static final String ENDPOINT = "@PLAY_VERIFY_URL@";
    static boolean configured() { return !ENDPOINT.isEmpty(); }

    static String check(String token) {
        HttpsURLConnection connection = null;
        try {
            byte[] payload = new JSONObject().put("token", token).toString().getBytes(StandardCharsets.UTF_8);
            connection = (HttpsURLConnection) URI.create(ENDPOINT).toURL().openConnection();
            connection.setConnectTimeout(5000);
            connection.setReadTimeout(12000);
            connection.setInstanceFollowRedirects(false);
            connection.setUseCaches(false);
            connection.setRequestMethod("POST");
            connection.setRequestProperty("Content-Type", "application/json");
            connection.setFixedLengthStreamingMode(payload.length);
            connection.setDoOutput(true);
            try (OutputStream out = connection.getOutputStream()) {
                out.write(payload);
            }
            if (connection.getResponseCode() != 200) return "offline";
            try (InputStream in = connection.getInputStream()) {
                ByteArrayOutputStream response = new ByteArrayOutputStream();
                byte[] buffer = new byte[256];
                int n;
                while ((n = in.read(buffer)) != -1) {
                    if (response.size() + n > 512) return "unverified";
                    response.write(buffer, 0, n);
                }
                return new JSONObject(response.toString("UTF-8")).getString("state");
            }
        } catch (Exception ignored) {
            return "offline";
        } finally {
            if (connection != null) connection.disconnect();
        }
    }

    private Verifier() {}
}
