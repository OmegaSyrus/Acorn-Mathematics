import java.io.OutputStream;
import java.nio.file.Path;
import java.security.KeyFactory;
import java.security.KeyStore;
import java.security.MessageDigest;
import java.security.cert.Certificate;
import java.security.spec.X509EncodedKeySpec;
import java.util.Base64;
import java.util.HexFormat;
import java.util.jar.JarFile;

/** Host JDK source-file command. Never packaged in the game. */
class CheckPlay {
    public static void main(String[] args) throws Exception {
        String key = System.getenv("ACORN_PLAY_LICENSE_KEY");
        if (!key.isEmpty()) {
            var spec = new X509EncodedKeySpec(Base64.getDecoder().decode(key));
            KeyFactory.getInstance("RSA").generatePublic(spec);
        }
        if (args.length == 0) return; // inspection only
        if (key.isEmpty()) throw new IllegalArgumentException("Missing Play licensing public key");
        var store = KeyStore.getInstance(Path.of(System.getenv("ACORN_PLAY_UPLOAD_PATH")).toFile(),
                System.getenv("ACORN_PLAY_UPLOAD_PASSWORD").toCharArray());
        String alias = System.getenv("ACORN_PLAY_UPLOAD_USER");
        if (!store.isKeyEntry(alias)) throw new IllegalArgumentException("Invalid upload alias");
        Certificate expected = store.getCertificate(alias);
        byte[] digest = MessageDigest.getInstance("SHA-256").digest(expected.getEncoded());
        if (HexFormat.of().formatHex(digest).equals(args[0])) {
            throw new IllegalArgumentException("Do not use the private sideload key for Play");
        }
        if (args.length < 2) return; // preflight
        try (var jar = new JarFile(Path.of(args[1]).toFile(), true)) {
            for (var entry : java.util.Collections.list(jar.entries())) {
                if (entry.isDirectory() || entry.getName().startsWith("META-INF/")) continue;
                try (var in = jar.getInputStream(entry)) {
                    in.transferTo(OutputStream.nullOutputStream()); // triggers JAR verification
                }
                var signers = entry.getCodeSigners();
                if (signers == null || signers.length != 1 ||
                        !expected.equals(signers[0].getSignerCertPath().getCertificates().get(0))) {
                    throw new SecurityException("Unsigned entry or unexpected Play signer");
                }
            }
        }
    }
}
