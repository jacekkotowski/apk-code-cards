import java.io.ByteArrayInputStream;
import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import pl.codecards.*;

public class StoreT {
    static int n;
    static void ok(String name, boolean b) { if (!b) throw new AssertionError(name); n++; }
    public static void main(String[] a) throws Exception {
        File d = Files.createTempDirectory("cc").toFile(); Store s = new Store(d);
        ok("nothing saved yet reads as empty", s.load().isEmpty());
        s.save("{\"a\":\"żółć\"}"); ok("saved text comes back, Polish letters too", s.load().equals("{\"a\":\"żółć\"}"));
        s.save("2"); ok("saving again replaces it", s.load().equals("2"));
        ok("no half file is left", !new File(d, "progress.json.part").exists());
        s.keepUnreadable(); ok("an unreadable file is kept under another name", s.load().isEmpty() && new File(d, "progress-unreadable.json").exists());
        boolean refused = false; try { Store.text(new ByteArrayInputStream(new byte[Store.MAX + 1])); } catch (IOException e) { refused = true; }
        ok("a file too big to be a backup is refused", refused);
        ok("the root is the page", "index.html".equals(Serve.path("/")));
        ok("a pack is served", "packs/a.json".equals(Serve.path("/packs/a.json")));
        ok("parent folders are refused", Serve.path("/../x") == null && Serve.path("/a//b") == null);
        Token t = new Token(d); String good = "github_pat_" + "Ab1_".repeat(20);
        ok("no token reads as empty", t.load().isEmpty() && t.end().isEmpty());
        ok("what is not a GitHub token is refused", !t.save("hello") && !t.save("") && !t.save(null) && !t.save(good + "<b>") && t.load().isEmpty());
        ok("a pasted token loses its spaces and line breaks", t.save("  " + good + "\n") && t.load().equals(good));
        ok("the page can learn only the last four characters", t.end().equals("Ab1_"));
        ok("a refused token leaves the old one", !t.save("x") && t.load().equals(good));
        ok("a removed token is gone", t.remove() && t.load().isEmpty() && t.remove());
        System.out.println("java: " + n + " passed");
    }
}
