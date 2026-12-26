package org.oneplus8pro.switchtolinux;

import android.app.Activity;
import android.app.AlertDialog;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.View;
import android.view.Window;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * Experimental one-way frontend: ColorOS slot b -> Ubuntu Phosh slot a.
 *
 * The only state-changing action is delegated to the vendor
 * /system/bin/update_engine_client --oplus_switch_slot through Magisk su,
 * after the bundled preflight validates the device, slot, target payload
 * hashes and battery. It intentionally has no bootctl/qbootctl path.
 */
public class MainActivity extends Activity {
    private static final int BG = Color.rgb(9, 15, 29);
    private static final int CARD = Color.rgb(19, 29, 50);
    private static final int BLUE = Color.rgb(47, 124, 246);
    private static final int MUTED = Color.rgb(159, 176, 208);
    private static final int MINT = Color.rgb(103, 232, 196);
    private static final String HELPER_NAME = "switch-to-linux.sh";

    private final ExecutorService worker = Executors.newSingleThreadExecutor();
    private final Handler ui = new Handler(Looper.getMainLooper());
    private TextView checkOutput;
    private TextView result;
    private TextView rootLine;
    private Button switchButton;
    private Button refreshButton;
    private volatile boolean busy;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Window window = getWindow();
        window.setStatusBarColor(BG);
        window.setNavigationBarColor(BG);
        setContentView(buildUi());
        refreshPreflight();
    }

    private int dp(int n) {
        return Math.round(n * getResources().getDisplayMetrics().density);
    }

    private GradientDrawable rounded(int fill, int stroke, int radiusDp) {
        GradientDrawable d = new GradientDrawable();
        d.setColor(fill);
        d.setCornerRadius(dp(radiusDp));
        if (stroke != 0) d.setStroke(dp(1), stroke);
        return d;
    }

    private LinearLayout.LayoutParams lp(int w, int h, int top) {
        LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(w, h);
        p.topMargin = dp(top);
        return p;
    }

    private TextView label(String text, int sizeSp, int color, int style) {
        TextView v = new TextView(this);
        v.setText(text);
        v.setTextSize(sizeSp);
        v.setTextColor(color);
        v.setTypeface(Typeface.create("sans-serif", style));
        v.setLineSpacing(0, 1.12f);
        return v;
    }

    private LinearLayout card(String caption, String os, String detail, String slot) {
        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setPadding(dp(20), dp(15), dp(20), dp(15));
        box.setBackground(rounded(CARD, Color.rgb(38, 54, 84), 18));

        TextView cap = label(caption, 12, Color.rgb(129, 148, 184), Typeface.BOLD);
        cap.setLetterSpacing(0.08f);
        box.addView(cap);
        box.addView(label(os, 26, Color.WHITE, Typeface.BOLD), lp(-1, -2, 3));
        box.addView(label(detail, 14, MUTED, Typeface.NORMAL));
        TextView sl = label(slot, 13, MINT, Typeface.BOLD);
        sl.setTypeface(Typeface.MONOSPACE);
        box.addView(sl, lp(-1, -2, 5));
        return box;
    }

    private View buildUi() {
        ScrollView scroll = new ScrollView(this);
        scroll.setBackgroundColor(BG);
        scroll.setFillViewport(true);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(dp(24), dp(46), dp(24), dp(28));
        scroll.addView(root);

        TextView eyebrow = label("ONEPLUS 8 PRO  ·  COLOROS → PHOSH", 11,
                Color.rgb(127, 147, 187), Typeface.BOLD);
        eyebrow.setLetterSpacing(0.12f);
        root.addView(eyebrow);
        root.addView(label("切换到 Linux", 34, Color.WHITE, Typeface.BOLD), lp(-1, -2, 4));
        TextView sub = label("实验性单向方案：只调用 ColorOS 厂商 update_engine 切槽入口。", 15, MUTED,
                Typeface.NORMAL);
        root.addView(sub, lp(-1, -2, 4));

        root.addView(card("当前运行", "Android · ColorOS",
                "13.1.0.190(CN01) · Magisk root", "SLOT  B"), lp(-1, -2, 18));
        root.addView(card("下一次启动", "Linux · Ubuntu Phosh",
                "Phosh · kernel 7.2.0 · camera calibrated", "SLOT  A"), lp(-1, -2, 10));

        TextView warning = label(
                "安全提示：本应用不会调用 qbootctl/bootctl，也不会直接写 /dev 块设备；但 ColorOS 厂商接口仍会更新启动选择元数据。请先备份并保留 fastboot set_active b 恢复方式。",
                13, Color.rgb(255, 212, 155), Typeface.NORMAL);
        warning.setPadding(dp(14), dp(12), dp(14), dp(12));
        warning.setBackground(rounded(Color.rgb(45, 33, 21), Color.rgb(96, 67, 31), 12));
        root.addView(warning, lp(-1, -2, 14));

        rootLine = label("Root: 检查中…", 13, MUTED, Typeface.NORMAL);
        root.addView(rootLine, lp(-1, -2, 12));
        checkOutput = label("正在运行只读预检…", 13, MINT, Typeface.NORMAL);
        checkOutput.setTypeface(Typeface.MONOSPACE);
        checkOutput.setLineSpacing(0, 1.16f);
        root.addView(checkOutput, lp(-1, -2, 6));

        switchButton = new Button(this);
        switchButton.setText("正在检查…");
        switchButton.setTextSize(20);
        switchButton.setTextColor(Color.WHITE);
        switchButton.setAllCaps(false);
        switchButton.setTypeface(Typeface.create("sans-serif", Typeface.BOLD));
        switchButton.setEnabled(false);
        switchButton.setBackground(rounded(BLUE, 0, 18));
        switchButton.setOnClickListener(v -> confirmSwitch());
        root.addView(switchButton, lp(-1, dp(64), 18));

        refreshButton = new Button(this);
        refreshButton.setText("重新运行只读预检");
        refreshButton.setTextSize(14);
        refreshButton.setTextColor(MUTED);
        refreshButton.setAllCaps(false);
        refreshButton.setBackground(rounded(BG, Color.rgb(51, 70, 99), 12));
        refreshButton.setOnClickListener(v -> refreshPreflight());
        root.addView(refreshButton, lp(-1, dp(46), 10));

        result = label("", 13, MUTED, Typeface.NORMAL);
        root.addView(result, lp(-1, -2, 12));
        return scroll;
    }

    private static class CmdResult {
        int code;
        String out;
    }

    private static CmdResult runCmd(String... argv) throws Exception {
        Process p = new ProcessBuilder(argv).redirectErrorStream(true).start();
        StringBuilder out = new StringBuilder();
        try (BufferedReader r = new BufferedReader(
                new InputStreamReader(p.getInputStream(), StandardCharsets.UTF_8))) {
            String line;
            while ((line = r.readLine()) != null) out.append(line).append('\n');
        }
        CmdResult res = new CmdResult();
        res.code = p.waitFor();
        res.out = out.toString().trim();
        return res;
    }

    private File copyHelperAsset() throws Exception {
        File dst = new File(getFilesDir(), HELPER_NAME);
        try (InputStream in = getAssets().open(HELPER_NAME);
             FileOutputStream out = new FileOutputStream(dst)) {
            byte[] buf = new byte[8192];
            int n;
            while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
        }
        return dst;
    }

    private static String shellQuote(String s) {
        return "'" + s.replace("'", "'\\''") + "'";
    }

    private void refreshPreflight() {
        if (busy) return;
        busy = true;
        switchButton.setEnabled(false);
        switchButton.setText("正在检查…");
        refreshButton.setEnabled(false);
        rootLine.setText("Root: 正在请求 Magisk su 并运行只读预检…");
        checkOutput.setText("检查设备、槽位、目标镜像哈希与电量…");
        result.setText("");

        worker.execute(() -> {
            String output;
            boolean ok = false;
            String rootText;
            try {
                File helper = copyHelperAsset();
                CmdResult id = runCmd("su", "-c", "id");
                if (id.code != 0 || !id.out.contains("uid=0")) {
                    output = "需要 Magisk root：su 未返回 uid=0。\n" + id.out;
                    rootText = "Root: 不可用或未授权";
                } else {
                    rootText = "Root: Magisk root 可用 (uid=0)";
                    CmdResult r = runCmd("su", "-c",
                            "sh " + shellQuote(helper.getAbsolutePath()) + " preflight");
                    output = r.out;
                    ok = r.code == 0 && r.out.contains("PREFLIGHT_OK");
                }
            } catch (Exception e) {
                output = "无法调用 su/helper：" + e;
                rootText = "Root: 检查失败";
            }
            final String finalOut = output;
            final String finalRoot = rootText;
            final boolean finalOk = ok;
            ui.post(() -> {
                busy = false;
                rootLine.setText(finalRoot);
                checkOutput.setText(finalOut);
                refreshButton.setEnabled(true);
                switchButton.setEnabled(finalOk);
                switchButton.setText(finalOk ? "切换并重启进入 Linux  →" : "预检未通过，不能切换");
            });
        });
    }

    private void confirmSwitch() {
        if (busy || !switchButton.isEnabled()) return;
        new AlertDialog.Builder(this)
            .setTitle("确认切换到 Linux")
            .setMessage("将调用 ColorOS 厂商的 update_engine_client --oplus_switch_slot，请求下次从 slot a 的 Ubuntu Phosh 启动，并立即重启。\n\n该厂商接口会更新启动选择元数据，仍存在启动失败风险。请确认已有备份和 fastboot 恢复手段。\n\n继续吗？")
            .setNegativeButton("取消", null)
            .setPositiveButton("切换并重启", (dialog, which) -> switchNow())
            .show();
    }

    private void switchNow() {
        if (busy) return;
        busy = true;
        switchButton.setEnabled(false);
        refreshButton.setEnabled(false);
        switchButton.setText("正在请求厂商切槽…");
        result.setText("正在再次预检；通过后只调用 update_engine_client --oplus_switch_slot。");
        worker.execute(() -> {
            String out;
            int code;
            try {
                File helper = copyHelperAsset();
                CmdResult r = runCmd("su", "-c",
                        "sh " + shellQuote(helper.getAbsolutePath()) + " switch");
                code = r.code;
                out = r.out;
            } catch (Exception e) {
                code = -1;
                out = e.toString();
            }
            final String finalOut = out;
            final int finalCode = code;
            ui.post(() -> {
                busy = false;
                refreshButton.setEnabled(true);
                if (finalOut.contains("switch_requested_vendor_rc=0")) {
                    switchButton.setText("已提交，设备正在重启…");
                    result.setText(finalOut);
                } else {
                    switchButton.setEnabled(false);
                    switchButton.setText("切换失败，未重启（可重新检查）");
                    result.setText("切换失败或未完成：\n" + finalOut + "\n退出码: " + finalCode);
                }
            });
        });
    }
}
