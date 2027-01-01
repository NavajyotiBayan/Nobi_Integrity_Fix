/**
 * Nobi Integrity Fix - WebUI Controller (Vector Material Design 3 · v1.0.8)
 * KernelSU Wallpaper Monet (/internal/colors.css), Edge-to-Edge Insets & Offline-First Controls
 */

(function () {
  'use strict';

  var MOD = "/data/adb/modules/tricky_store";
  var CFG = "/data/adb/tricky_store";
  var STORE = MOD + "/as_store.sh";
  var KEYBOX = CFG + "/keybox.xml";

  var FINTECH_KEYWORDS = [
    "pay", "wallet", "bank", "fintech", "money", "cash", "crypto", "binance",
    "revolut", "chime", "monzo", "venmo", "paisa", "spay", "samsungpay", "upi"
  ];
  var DETECTOR_KEYWORDS = [
    "root", "integrity", "checker", "safetynet", "detector", "nativetest",
    "keyattestation", "rootbeer", "hunter"
  ];
  var KNOWN_APP_NAMES = {
    "com.google.android.gms": "Google Play Services",
    "com.android.vending": "Google Play Store",
    "com.google.android.gsf": "Google Services Framework",
    "com.google.android.apps.walletnfcrel": "Google Wallet",
    "com.google.android.apps.nbu.paisa.user": "Google Pay (Tez)",
    "com.samsung.android.spay": "Samsung Wallet",
    "io.github.vvb2060.keyattestation": "Key Attestation",
    "com.henrikherzig.playintegritychecker": "Play Integrity Checker",
    "gr.nikolasspyr.integritycheck": "Play Integrity API Checker",
    "rikka.safetynetchecker": "SafetyNet Checker",
    "icu.nullptr.nativetest": "Native Test",
    "com.eltavine.duckdetector": "Duck Detector",
    "com.scottyab.rootbeer.sample": "RootBeer Sample",
    "com.anu.developers3k.rootchecker": "Root Checker",
    "com.joeykrim.rootcheck": "Root Check",
    "com.revolut.revolut": "Revolut",
    "com.binance.dev": "Binance",
    "com.paypal.android.p2pmobile": "PayPal",
    "net.one97.paytm": "Paytm",
    "com.phonepe.app": "PhonePe",
    "in.org.npci.upiapp": "BHIM UPI"
  };

  var DEVICE_LABELS = {
    bluejay: "Google Pixel 6a (bluejay)",
    oriole: "Google Pixel 6 (oriole)",
    raven: "Google Pixel 6 Pro (raven)",
    panther: "Google Pixel 7 (panther)",
    cheetah: "Google Pixel 7 Pro (cheetah)",
    lynx: "Google Pixel 7a (lynx)",
    shiba: "Google Pixel 8 (shiba)",
    husky: "Google Pixel 8 Pro (husky)",
    akita: "Google Pixel 8a (akita)",
    tokay: "Google Pixel 9 (tokay)",
    caiman: "Google Pixel 9 Pro (caiman)",
    komodo: "Google Pixel 9 Pro XL (komodo)",
    comet: "Google Pixel 9 Pro Fold (comet)",
    tegu: "Google Pixel 9a (tegu)",
    frankel: "Google Pixel 10 (frankel)",
    blazer: "Google Pixel 10 Pro (blazer)",
    mustang: "Google Pixel 10 Pro XL (mustang)",
    rango: "Google Pixel 10 Pro Fold (rango)",
    stallion: "Google Pixel 10a (stallion)",
    cubs: "Google Pixel 11 (cubs)",
    grizzly: "Google Pixel 11 Pro (grizzly)",
    kodiak: "Google Pixel 11 Pro XL (kodiak)",
    yogi: "Google Pixel 11 Pro Fold (yogi)",
    felix: "Google Pixel Fold (felix)",
    tangorpro: "Google Pixel Tablet (tangorpro) [STRONG]"
  };

  var SPOOF_KEYS = [
    "spoofBuild", "spoofProps", "spoofVendingFinger",
    "spoofProvider", "spoofSignature", "spoofVendingSdk"
  ];
  var DEFAULT_SPOOF_FLAGS = {
    spoofBuild: "1", spoofProps: "1", spoofVendingFinger: "1",
    spoofProvider: "0", spoofSignature: "0", spoofVendingSdk: "0"
  };
  var SHEET_TITLES = {
    sheetKeybox: "Keybox & Google CRL",
    sheetProfiles: "Profiles & Patch",
    sheetTargets: "Targets & Routing",
    sheetEngine: "System & Appearance"
  };
  var PALETTE_LABELS = {
    auto: "System Auto",
    pixel: "Pixel Blue",
    forest: "Forest Green",
    sunset: "Sunset Coral",
    violet: "Deep Violet",
    amoled: "AMOLED Pitch"
  };

  function $(id) { return document.getElementById(id); }

  function safeStorageGet(k, def) {
    try { return localStorage.getItem(k) || def; } catch (e) { return def; }
  }
  function safeStorageSet(k, v) {
    try { localStorage.setItem(k, v); } catch (e) {}
  }

  var dom = {
    appVersion: $("appVersion"),
    deviceSubtitle: $("deviceSubtitle"),
    metaThemeColor: $("metaThemeColor"),
    m3TopBar: $("m3TopBar"),
    linProgress: $("linProgress"),
    viewHome: $("viewHome"),
    navBtns: document.querySelectorAll(".m3-nav-btn"),

    btnTerminalToggle: $("btnTerminalToggle"),
    btnClearConsole: $("btnClearConsole"),
    btnCloseConsole: $("btnCloseConsole"),
    consoleScrim: $("consoleScrim"),
    terminalDrawer: $("terminalDrawer"),
    terminalOutput: $("terminalOutput"),
    logSrcBtns: document.querySelectorAll(".log-src"),
    btnRefreshStatus: $("btnRefreshStatus"),
    btnThemeToggle: $("btnThemeToggle"),
    themeIcon: $("themeIcon"),
    m3Toast: $("m3Toast"),
    toastSpinner: $("toastSpinner"),
    toastIcon: $("toastIcon"),
    toastMsg: $("toastMsg"),

    // Mission Control Home
    heroCard: $("heroCard"),
    heroVerdictBadge: $("heroVerdictBadge"),
    heroEngineBadge: $("heroEngineBadge"),
    heroStatusText: $("heroStatusText"),
    heroEngineDesc: $("heroEngineDesc"),
    heroSpoofModel: $("heroSpoofModel"),
    tierBoxBasic: $("tierBoxBasic"),
    tierBoxDevice: $("tierBoxDevice"),
    tierBoxStrong: $("tierBoxStrong"),
    btnHeroVerify: $("btnHeroVerify"),
    actDeepCleanGms: $("actDeepCleanGms"),
    actSyncKeybox: $("actSyncKeybox"),
    actQuickCrl: $("actQuickCrl"),
    actCollectLogs: $("actCollectLogs"),
    actJoinTelegram: $("actJoinTelegram"),

    badgeDoctorSummary: $("badgeDoctorSummary"),
    cardPipelineHealth: $("cardPipelineHealth"),
    btnRunDoctor: $("btnRunDoctor"),
    docSelinux: $("docSelinux"),
    docBoot: $("docBoot"),
    docKeystoreLbl: $("docKeystoreLbl"),
    docKeystore: $("docKeystore"),
    docTee: $("docTee"),
    docPatch: $("docPatch"),
    docCrl: $("docCrl"),
    docIssuesBox: $("docIssuesBox"),

    launchKeybox: $("launchKeybox"),
    badgeCertExpires: $("badgeCertExpires"),
    heroKeyboxName: $("heroKeyboxName"),
    bentoPatchPill: $("bentoPatchPill"),
    bentoModelVal: $("bentoModelVal"),
    bentoProfileSrc: $("bentoProfileSrc"),
    tileTagApps: $("tileTagApps"),
    bentoSyncMeta: $("bentoSyncMeta"),

    // Keybox Sheet
    cardKeyboxCertHealth: $("cardKeyboxCertHealth"),
    badgeShieldStatus: $("badgeShieldStatus"),
    kbCadenceDesc: $("kbCadenceDesc"),
    kbCadencePill: $("kbCadencePill"),
    btnTriggerKeyboxSync: $("btnTriggerKeyboxSync"),
    swAutoKb: $("swAutoKb"),
    swCustomKb: $("swCustomKb"),
    lblCertHealthTitle: $("lblCertHealthTitle"),
    lblKeyboxMeta: $("lblKeyboxMeta"),
    tagCertEcdsa: $("tagCertEcdsa"),
    tagCertRsa: $("tagCertRsa"),
    badgeCrlStatus: $("badgeCrlStatus"),
    tagCertCount: $("tagCertCount"),
    lblCertSubject: $("lblCertSubject"),
    lblCertNotAfter: $("lblCertNotAfter"),
    lblCertRoot: $("lblCertRoot"),
    lblCertSerial: $("lblCertSerial"),
    lblCertWarning: $("lblCertWarning"),
    btnCheckCrl: $("btnCheckCrl"),
    btnRotateBackup: $("btnRotateBackup"),
    kbFilePicker: $("kbFilePicker"),
    kbPasteInput: $("kbPasteInput"),
    btnImportKeyboxXml: $("btnImportKeyboxXml"),

    // Profiles Sheet
    tagOnlineStatus: $("tagOnlineStatus"),
    selOnlineProfile: $("selOnlineProfile"),
    btnApplySelectedProfile: $("btnApplySelectedProfile"),
    btnFetchOnlineProfiles: $("btnFetchOnlineProfiles"),
    btnToggleRaw: $("btnToggleRaw"),
    pifFilePicker: $("pifFilePicker"),
    pifFormFields: $("pifFormFields"),
    pifRawContainer: $("pifRawContainer"),
    pifMfgInput: $("pifMfgInput"),
    pifModelInput: $("pifModelInput"),
    pifProductInput: $("pifProductInput"),
    pifDeviceInput: $("pifDeviceInput"),
    pifFpInput: $("pifFpInput"),
    pifPatchInput: $("pifPatchInput"),
    pifSdkInput: $("pifSdkInput"),
    pifRawInput: $("pifRawInput"),
    btnApplyCustomPif: $("btnApplyCustomPif"),
    btnResetDefaultPif: $("btnResetDefaultPif"),
    patchSystemInput: $("patchSystemInput"),
    patchVendorInput: $("patchVendorInput"),
    patchBootInput: $("patchBootInput"),
    btnSavePartitionPatches: $("btnSavePartitionPatches"),
    btnClearPartitionPatches: $("btnClearPartitionPatches"),

    // Targets Sheet
    targetCountBadge: $("targetCountBadge"),
    btnResetSafeTargets: $("btnResetSafeTargets"),
    btnRebuildTargets: $("btnRebuildTargets"),
    appSearchInput: $("appSearchInput"),
    filterChips: document.querySelectorAll(".filter-chip"),
    appListContainer: $("appListContainer"),
    customPkgInput: $("customPkgInput"),
    btnAddCustomPkg: $("btnAddCustomPkg"),
    perAppKbFilePicker: $("perAppKbFilePicker"),
    perAppKbNameInput: $("perAppKbNameInput"),
    perAppKbXmlInput: $("perAppKbXmlInput"),
    btnImportPerAppKb: $("btnImportPerAppKb"),

    // Engine & Appearance Sheet
    lblThemeSource: $("lblThemeSource"),
    badgeThemeMode: $("badgeThemeMode"),
    themeModeChips: document.querySelectorAll(".theme-mode-chip"),
    paletteChips: document.querySelectorAll(".palette-chip"),
    eyeToggleBtns: document.querySelectorAll("[data-toggle-eye]"),
    swAutoFp: $("swAutoFp"),
    swRomBlock: $("swRomBlock"),
    swHideRomMarkers: $("swHideRomMarkers"),
    swSpoofPatchProps: $("swSpoofPatchProps"),
    swLogcatCleanup: $("swLogcatCleanup"),
    swDenylistGms: $("swDenylistGms"),
    descDenylistGms: $("descDenylistGms"),
    swStatusInd: $("swStatusInd"),
    swBootloopGuard: $("swBootloopGuard"),
    spoofFlagsGrid: $("spoofFlagsGrid"),
    btnReapplySpoof: $("btnReapplySpoof"),
    selBackupArchive: $("selBackupArchive"),
    btnRestoreConfig: $("btnRestoreConfig"),
    btnBackupConfig: $("btnBackupConfig"),
    btnEngineLogs: $("btnEngineLogs"),
    btnResetDefaults: $("btnResetDefaults")
  };

  var initialTheme = safeStorageGet("nobi_theme", "auto");
  if (!safeStorageGet("nobi_v2_theme_init", "")) {
    safeStorageSet("nobi_v2_theme_init", "1");
    if (initialTheme === "dark") {
      initialTheme = "auto";
      safeStorageSet("nobi_theme", "auto");
    }
  }

  var state = {
    theme: initialTheme,
    palette: safeStorageGet("nobi_palette", "auto"),
    rootMgr: "Root",
    activeSheet: null,
    logMode: "live",
    sessionLogs: [],
    customKeybox: false,
    intervalSec: "86400",
    pifModel: "",
    pifName: "",
    lastSyncedCertSig: null,
    lastParsedXml: "",
    currentFilter: "all",
    targetModeMap: {},
    targetKbMap: {},
    availableKeyboxes: ["keybox.xml"],
    targetPkgs: [],
    installedPkgs: [],
    systemPkgs: [],
    systemPkgsLoaded: false,
    targetsLoaded: false,
    backupsLoaded: false,
    lastDescLine: "",
    doctorKbErr: "",
    refreshSeq: 0,
    spoofFlags: Object.assign({}, DEFAULT_SPOOF_FLAGS)
  };

  function shq(s) {
    return "'" + String(s).replace(/'/g, "'\\''") + "'";
  }

  function escapeHtml(str) {
    return String(str || "")
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;")
      .replace(/'/g, "&#39;");
  }

  function sanitizeSecrets(str) {
    if (!str) return "";
    var s = String(str)
      .replace(/<PrivateKey[^>]*>[\s\S]*?<\/PrivateKey>/gi, "<PrivateKey>[REDACTED_PRIVATE_KEY]</PrivateKey>")
      .replace(/-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----[\s\S]*?-----END [A-Z0-9 ]*PRIVATE KEY-----/gi, "[REDACTED_PRIVATE_KEY]")
      .replace(/(https?:\/\/)[^/@\s'"]+:[^/@\s'"]+@/gi, "$1[REDACTED]@")
      .replace(/([?&](?:secret|api_?key|access_?token|auth_?token|token|key|password|sig)=)[^&\s'"]+/gi, "$1[REDACTED]")
      .replace(/((?:Proxy-)?Authorization|X-API-Key|X-Auth-Token|(?:Set-)?Cookie):\s*[^"'}\r\n]+/gi, "$1: [REDACTED]")
      .replace(/(^|[^A-Za-z0-9_])(["']?(?:access_?token|auth_?token|api_?key|client_?secret|github_?token|password|sig|token)["']?\s*[:=]\s*["']?)[^\s&"',;}]+/gi, "$1$2[REDACTED]")
      .replace(/(token\s+)[^\s'"]+/gi, "$1[REDACTED]")
      .replace(/(ghp_[A-Za-z0-9_]+|github_pat_[A-Za-z0-9_]+|kbh_[A-Za-z0-9_-]+)/gi, "[REDACTED_TOKEN]");
    if (state.keyboxApiKey && state.keyboxApiKey.length >= 6) s = s.split(state.keyboxApiKey).join("[REDACTED_API_KEY]");
    if (state.keyboxToken && state.keyboxToken.length >= 6) s = s.split(state.keyboxToken).join("[REDACTED_TOKEN]");
    return s;
  }

  function ksuExec(cmd, timeoutMs) {
    var limit = timeoutMs || 20000;
    return new Promise(function (resolve) {
      if (typeof ksu === "undefined" || !ksu.exec) {
        resolve({ errno: 0, stdout: "", stderr: "preview mode" });
        return;
      }
      var cb = "__nobi_cb_" + Date.now() + "_" + Math.floor(Math.random() * 1e6);
      var done = false;
      var timer = setTimeout(function () {
        if (!done) {
          done = true;
          try { delete window[cb]; } catch (e) { window[cb] = null; }
          resolve({ errno: -1, stdout: "", stderr: "execution timeout (" + Math.round(limit / 1000) + "s)" });
        }
      }, limit);

      function finish(errno, stdout, stderr) {
        if (done) return;
        done = true;
        clearTimeout(timer);
        try { delete window[cb]; } catch (e) { window[cb] = null; }
        resolve({ errno: errno, stdout: stdout || "", stderr: stderr || "" });
      }

      window[cb] = function (errno, stdout, stderr) { finish(errno, stdout, stderr); };
      try {
        var ret = ksu.exec(cmd, "{}", cb);
        if (ret && typeof ret.then === "function") {
          ret.then(function (res) {
            if (res && typeof res === "object") {
              finish(typeof res.errno !== "undefined" ? res.errno : 0, res.stdout, res.stderr);
            } else {
              finish(0, String(res || ""), "");
            }
          }).catch(function (err) {
            finish(-1, "", String(err));
          });
        }
      } catch (e) {
        finish(-1, "", String(e));
      }
    });
  }

  function afterPaint(fn) {
    if (typeof fn !== "function") return;
    if (document.hidden || typeof requestAnimationFrame !== "function") {
      setTimeout(fn, 0);
      return;
    }
    requestAnimationFrame(function () {
      requestAnimationFrame(function () { setTimeout(fn, 0); });
    });
  }

  function ksuExecDeferred(cmd, timeoutMs) {
    return new Promise(function (resolve) {
      afterPaint(function () {
        ksuExec(cmd, timeoutMs).then(resolve);
      });
    });
  }

  function setBootSkeleton(on) {
    [dom.heroCard, dom.cardPipelineHealth].forEach(function (el) {
      if (el) el.classList.toggle("is-skeleton", !!on);
    });
  }

  function showTargetSkeleton(count) {
    if (!dom.appListContainer) return;
    var rows = [];
    for (var i = 0; i < (count || 4); i++) {
      rows.push('<div class="skeleton-row"><div class="skeleton-bar" style="width:' + (42 + (i % 3) * 14) + '%;"></div><div class="skeleton-bar" style="width:' + (64 + (i % 2) * 15) + '%;height:9px;"></div></div>');
    }
    dom.appListContainer.innerHTML = rows.join("");
  }

  var pressTarget = null;
  var reducedMotion = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  function spawnRipple(host, ev) {
    if (reducedMotion || !host || !host.classList || !host.classList.contains("rpl-host")) return;
    var hasPt = !!(ev && typeof ev.clientX === "number" && ev.clientX > 0);
    var ptX = hasPt ? ev.clientX : 0;
    var ptY = hasPt ? ev.clientY : 0;
    var paintRpl = function () {
      if (!host.isConnected) return;
      var rect = host.getBoundingClientRect();
      if (!rect || rect.width <= 0 || rect.height <= 0) return;
      var size = Math.max(rect.width, rect.height);
      var cx = hasPt ? (ptX - rect.left) : (rect.width / 2);
      var cy = hasPt ? (ptY - rect.top) : (rect.height / 2);
      var span = document.createElement("span");
      span.className = "md-rpl";
      span.style.width = size + "px";
      span.style.height = size + "px";
      span.style.left = (cx - size / 2) + "px";
      span.style.top = (cy - size / 2) + "px";
      host.appendChild(span);
      setTimeout(function () { if (span.parentNode) span.parentNode.removeChild(span); }, 460);
    };
    if (typeof requestAnimationFrame === "function") requestAnimationFrame(paintRpl);
    else paintRpl();
  }
  document.addEventListener("pointerdown", function (ev) {
    var t = ev.target && ev.target.closest ? ev.target.closest(".rpl-host, .btn, .quick-btn, .icon-btn, .chip, .seg-chip, .flag-chip, .filter-chip, .mode-chip, .mode-btn, .m3-nav-btn, .overview-row, .vec-cta-primary, .vec-cta-secondary") : null;
    if (pressTarget && pressTarget !== t) pressTarget.classList.remove("pressed");
    pressTarget = t;
    if (t) {
      t.classList.add("pressed");
      spawnRipple(t, ev);
    }
  }, { passive: true });
  function clearPressed() {
    if (pressTarget) { pressTarget.classList.remove("pressed"); pressTarget = null; }
  }
  document.addEventListener("pointerup", clearPressed, { passive: true });
  document.addEventListener("pointercancel", clearPressed, { passive: true });

  var linearBusyCount = 0;
  function setLinearBusy(busy) {
    linearBusyCount = Math.max(0, linearBusyCount + (busy ? 1 : -1));
    if (dom.linProgress) dom.linProgress.classList.toggle("active", linearBusyCount > 0);
  }

  var currentActionBtn = null;
  var activeSpinOwner = null;
  function runAction(btn, workingLabel, fn) {
    if (!btn || btn.classList.contains("btn-loading")) return;
    btn.classList.add("btn-loading");
    setLinearBusy(true);
    var origHtml = workingLabel ? btn.innerHTML : null;
    if (workingLabel) {
      btn.innerHTML = '<span class="ring-spinner"></span><span>' + escapeHtml(workingLabel) + "</span>";
    }
    var finished = false;
    var done = function () {
      if (finished) return;
      finished = true;
      btn.classList.remove("btn-loading");
      setLinearBusy(false);
      if (workingLabel) btn.innerHTML = origHtml;
      if (activeSpinOwner === btn && dom.m3Toast) {
        activeSpinOwner = null;
        dom.m3Toast.classList.remove("show");
      }
    };
    afterPaint(function () {
      try {
        currentActionBtn = btn;
        var p = fn();
        currentActionBtn = null;
        if (p && typeof p.then === "function") p.then(done, done);
        else done();
      } catch (e) {
        currentActionBtn = null;
        done();
      }
    });
  }

  function renderSessionLogs() {
    if (!dom.terminalOutput) return;
    if (!state.sessionLogs.length) {
      dom.terminalOutput.innerHTML = '<div class="log-line"><span class="log-time">[init]</span><span>Console ready.</span></div>';
      return;
    }
    var html = "";
    state.sessionLogs.forEach(function (entry) {
      var cls = entry.level === "ok" ? "log-ok" : (entry.level === "warn" ? "log-warn" : (entry.level === "err" ? "log-err" : ""));
      html += '<div class="log-line"><span class="log-time">[' + escapeHtml(entry.time) + ']</span><span class="' + cls + '">' + escapeHtml(entry.msg) + "</span></div>";
    });
    dom.terminalOutput.innerHTML = html;
    dom.terminalOutput.scrollTop = dom.terminalOutput.scrollHeight;
  }

  function logToTerminal(msg, level) {
    var clean = sanitizeSecrets(msg);
    var now = new Date().toTimeString().split(" ")[0];
    state.sessionLogs.push({ time: now, msg: clean, level: level || "" });
    if (state.sessionLogs.length > 120) state.sessionLogs.shift();
    if (state.logMode === "live") renderSessionLogs();
  }

  function loadDiskLog(mode) {
    if (!dom.terminalOutput) return;
    function renderDiskLines(stdout) {
      if (state.logMode !== mode) return;
      var lines = sanitizeSecrets(stdout || "(no output)").split("\n");
      var html = "";
      lines.forEach(function (ln) {
        if (!ln.trim()) return;
        html += '<div class="log-line"><span>' + escapeHtml(ln) + "</span></div>";
      });
      dom.terminalOutput.innerHTML = html || '<div class="log-line"><span>(empty)</span></div>';
      dom.terminalOutput.scrollTop = dom.terminalOutput.scrollHeight;
    }

    if (mode === "crash") {
      dom.terminalOutput.innerHTML = '<div class="log-line"><span class="log-time">[crash]</span><span>Reading crash report &amp; boot_trace...</span></div>';
      var crashCmd = '_cr=$(ls -t ' + shq(CFG + "/nobi/crash_reports") + '/crash_*.log 2>/dev/null | head -n 1); if [ -s "$_cr" ]; then tail -n 80 "$_cr"; elif [ -s ' + shq(CFG + "/nobi/logs/boot_trace.prev.log") + ' ]; then tail -n 60 ' + shq(CFG + "/nobi/logs/boot_trace.prev.log") + '; elif [ -s ' + shq(CFG + "/nobi/logs/tee_daemon.prev.log") + ' ]; then tail -n 60 ' + shq(CFG + "/nobi/logs/tee_daemon.prev.log") + '; else echo "(no crash reports recorded)"; fi';
      ksuExecDeferred(crashCmd, 10000).then(function (r) { renderDiskLines(r.stdout); });
      return;
    }

    var fileMap = {
      boot: CFG + "/nobi/logs/action-boot.log",
      autopif: CFG + "/nobi/logs/autopif.log",
      cleanup: CFG + "/nobi/logs/cleanup.log"
    };
    var path = fileMap[mode];
    if (!path) { renderSessionLogs(); return; }
    dom.terminalOutput.innerHTML = '<div class="log-line"><span class="log-time">[disk]</span><span>Reading ' + escapeHtml(path.split("/").pop()) + "...</span></div>";
    ksuExecDeferred("tail -n 60 " + shq(path) + " 2>/dev/null || echo '(log empty or not created yet)'", 10000).then(function (r) {
      renderDiskLines(r.stdout);
    });
  }

  var toastTimer = null;
  function showToast(msg, type) {
    var isSpin = type === "spin";
    if (!dom.m3Toast || !dom.toastMsg) return;
    activeSpinOwner = isSpin ? (currentActionBtn || true) : null;
    dom.toastMsg.textContent = sanitizeSecrets(msg);
    if (dom.toastSpinner) dom.toastSpinner.style.display = isSpin ? "inline-block" : "none";
    if (dom.toastIcon) {
      dom.toastIcon.style.display = isSpin ? "none" : "inline";
      dom.toastIcon.textContent = type === "err" ? "⚠" : (type === "warn" ? "!" : "✓");
      dom.toastIcon.style.color = type === "err" ? "var(--nobi-error)" : (type === "warn" ? "var(--warn)" : "var(--ok)");
    }
    dom.m3Toast.classList.add("show");
    clearTimeout(toastTimer);
    if (!isSpin) {
      toastTimer = setTimeout(function () { dom.m3Toast.classList.remove("show"); }, 2400);
    }
  }

  // Theme & KernelSU Material You Monet Engine
  var SUN_SVG = '<circle cx="12" cy="12" r="5"/><path d="M12 1v2M12 21v2M4.22 4.22l1.42 1.42M18.36 18.36l1.42 1.42M1 12h2M21 12h2M4.22 19.78l1.42-1.42M18.36 5.64l1.42-1.42"/>';
  var MOON_SVG = '<path d="M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79z"/>';
  var EYE_OPEN_SVG = '<path d="M1 12s4-8 11-8 11 8 11 8-4 8-11 8-11-8-11-8z"/><circle cx="12" cy="12" r="3"/>';
  var EYE_OFF_SVG = '<path d="M17.94 17.94A10.07 10.07 0 0 1 12 20c-7 0-11-8-11-8a18.45 18.45 0 0 1 5.06-5.94M9.9 4.24A9.12 9.12 0 0 1 12 4c7 0 11 8 11 8a18.5 18.5 0 0 1-2.16 3.19m-6.72-1.07a3 3 0 1 1-4.24-4.24"/><line x1="1" y1="1" x2="23" y2="23"/>';
  var prefersLightQuery = window.matchMedia ? window.matchMedia("(prefers-color-scheme: light)") : null;
  var resolvedThemeNow = "dark";

  var cachedHostMonet = null;
  function hasHostMonetTokens() {
    if (cachedHostMonet !== null) return cachedHostMonet;
    try {
      var cs = getComputedStyle(document.documentElement);
      cachedHostMonet = !!(
        cs.getPropertyValue("--md-sys-color-primary").trim() ||
        cs.getPropertyValue("--primary").trim() ||
        cs.getPropertyValue("--md-sys-color-surface").trim() ||
        cs.getPropertyValue("--surface").trim()
      );
      return cachedHostMonet;
    } catch (e) {
      return false;
    }
  }

  function applyAppearance(modeOpt, paletteOpt) {
    var mode = (modeOpt === "auto" || modeOpt === "dark" || modeOpt === "light") ? modeOpt : state.theme;
    if (mode !== "auto" && mode !== "dark" && mode !== "light") mode = "auto";
    var palette = PALETTE_LABELS[paletteOpt] ? paletteOpt : (PALETTE_LABELS[state.palette] ? state.palette : "auto");

    state.theme = mode;
    state.palette = palette;
    safeStorageSet("nobi_theme", mode);
    safeStorageSet("nobi_palette", palette);

    var sysMode = (prefersLightQuery && prefersLightQuery.matches) ? "light" : "dark";
    var effectiveTheme = mode === "auto" ? sysMode : mode;
    resolvedThemeNow = effectiveTheme;

    var canMonet = palette === "auto" && effectiveTheme === sysMode;
    var rootEl = document.documentElement;
    rootEl.setAttribute("data-theme", effectiveTheme);
    rootEl.setAttribute("data-palette", palette);
    rootEl.setAttribute("data-monet-sync", canMonet ? "1" : "0");
    rootEl.setAttribute("data-forced-light", (sysMode === "dark" && effectiveTheme === "light") ? "1" : "0");

    if (dom.themeIcon) dom.themeIcon.innerHTML = effectiveTheme === "dark" ? SUN_SVG : MOON_SVG;
    if (dom.themeModeChips) {
      dom.themeModeChips.forEach(function (c) {
        c.classList.toggle("active", c.getAttribute("data-theme-mode") === mode);
      });
    }
    if (dom.paletteChips) {
      dom.paletteChips.forEach(function (c) {
        c.classList.toggle("active", c.getAttribute("data-palette") === palette);
      });
    }

    if (dom.badgeThemeMode) {
      var themeLabel = effectiveTheme === "light" ? "Light" : "Dark";
      dom.badgeThemeMode.textContent = mode === "auto" ? ("Auto · " + themeLabel) : themeLabel;
    }
    var themeSnap = effectiveTheme;
    var paletteSnap = palette;
    var canMonetSnap = canMonet;
    afterPaint(function () {
      if (resolvedThemeNow !== themeSnap || state.palette !== paletteSnap) return;
      var hostMonetActive = canMonetSnap && hasHostMonetTokens();
      if (dom.lblThemeSource) {
        if (hostMonetActive) dom.lblThemeSource.textContent = "System Dynamic Colors";
        else if (paletteSnap !== "auto") dom.lblThemeSource.textContent = "Accent Palette · " + PALETTE_LABELS[paletteSnap];
        else if (!canMonetSnap) dom.lblThemeSource.textContent = "Accent Palette · " + (themeSnap === "light" ? "Light" : "Dark");
        else dom.lblThemeSource.textContent = "Default Accent (Pixel Blue)";
      }
      if (dom.metaThemeColor) {
        var fallbackBg = themeSnap === "dark" ? (paletteSnap === "amoled" ? "#000000" : "#111318") : "#f8f9fd";
        try {
          var surfaceBg = getComputedStyle(rootEl).getPropertyValue("--nobi-surface").trim();
          dom.metaThemeColor.setAttribute("content", surfaceBg || fallbackBg);
        } catch (e) {
          dom.metaThemeColor.setAttribute("content", fallbackBg);
        }
      }
    });
  }

  if (prefersLightQuery) {
    var onSystemThemeChange = function () {
      if (state.theme === "auto" || state.palette === "auto") applyAppearance(state.theme, state.palette);
    };
    if (prefersLightQuery.addEventListener) prefersLightQuery.addEventListener("change", onSystemThemeChange);
    else if (prefersLightQuery.addListener) prefersLightQuery.addListener(onSystemThemeChange);
  }
  if (dom.btnThemeToggle) {
    dom.btnThemeToggle.addEventListener("click", function () {
      applyAppearance(resolvedThemeNow === "dark" ? "light" : "dark", state.palette);
    });
  }
  if (dom.themeModeChips) {
    dom.themeModeChips.forEach(function (chip) {
      chip.addEventListener("click", function () {
        applyAppearance(chip.getAttribute("data-theme-mode") || "auto", state.palette);
      });
    });
  }
  if (dom.paletteChips) {
    dom.paletteChips.forEach(function (chip) {
      chip.addEventListener("click", function () {
        applyAppearance(state.theme, chip.getAttribute("data-palette") || "auto");
      });
    });
  }
  if (dom.eyeToggleBtns) {
    dom.eyeToggleBtns.forEach(function (btn) {
      btn.addEventListener("click", function () {
        var targetId = btn.getAttribute("data-toggle-eye");
        var input = targetId ? $(targetId) : null;
        if (!input) return;
        var showPlain = input.type === "password";
        input.type = showPlain ? "text" : "password";
        btn.setAttribute("aria-pressed", showPlain ? "true" : "false");
        btn.innerHTML = '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">' + (showPlain ? EYE_OFF_SVG : EYE_OPEN_SVG) + "</svg>";
      });
    });
  }
  window.addEventListener("scroll", function () {
    if (dom.m3TopBar) dom.m3TopBar.classList.toggle("elevated", (window.scrollY || 0) > 8);
  }, { passive: true });

  // Console Drawer + Log Tabs
  function toggleConsole(force) {
    if (!dom.terminalDrawer) return;
    var open = typeof force === "boolean" ? force : !dom.terminalDrawer.classList.contains("open");
    dom.terminalDrawer.classList.toggle("open", open);
    if (dom.consoleScrim) dom.consoleScrim.classList.toggle("open", open);
    if (dom.btnTerminalToggle) dom.btnTerminalToggle.classList.toggle("active", open);
    if (open && state.logMode !== "live") loadDiskLog(state.logMode);
  }
  if (dom.btnTerminalToggle) dom.btnTerminalToggle.addEventListener("click", function () { toggleConsole(); });
  if (dom.consoleScrim) dom.consoleScrim.addEventListener("click", function () { toggleConsole(false); });
  if (dom.btnCloseConsole) dom.btnCloseConsole.addEventListener("click", function () { toggleConsole(false); });
  if (dom.btnClearConsole) {
    dom.btnClearConsole.addEventListener("click", function () {
      state.sessionLogs = [];
      renderSessionLogs();
    });
  }
  dom.logSrcBtns.forEach(function (btn) {
    btn.addEventListener("click", function () {
      var src = btn.getAttribute("data-logsrc") || "live";
      state.logMode = src;
      dom.logSrcBtns.forEach(function (b) { b.classList.toggle("active", b === btn); });
      if (src === "live") renderSessionLogs();
      else loadDiskLog(src);
    });
  });

  // Vector M3 Bottom Navigation + Android Back Gesture Support
  function showSheetUI(sheetId) {
    var normalized = (sheetId && SHEET_TITLES[sheetId]) ? sheetId : null;
    if (state.activeSheet === normalized && (normalized || (dom.viewHome && dom.viewHome.classList.contains("active")))) {
      if (window.scrollY > 0) window.scrollTo(0, 0);
      return;
    }
    state.activeSheet = normalized;
    if (dom.viewHome) dom.viewHome.classList.toggle("active", !normalized);
    Object.keys(SHEET_TITLES).forEach(function (id) {
      var el = $(id);
      if (el) el.classList.toggle("active", id === normalized);
    });
    if (dom.navBtns) {
      var activeNav = normalized || "viewHome";
      dom.navBtns.forEach(function (btn) {
        btn.classList.toggle("active", btn.getAttribute("data-nav") === activeNav);
      });
    }

    if (normalized === "sheetTargets" && !state.targetsLoaded) loadTargetApps();
    if (normalized === "sheetEngine" && !state.backupsLoaded) loadBackupsList();
    if (window.scrollY > 0) window.scrollTo(0, 0);
  }

  function openSheet(sheetId) {
    if (!sheetId || sheetId === "viewHome") {
      closeSheet();
      return;
    }
    if (state.activeSheet === sheetId) {
      if (window.scrollY > 0) window.scrollTo(0, 0);
      return;
    }
    try {
      if (state.activeSheet) history.replaceState({ nobiSheet: sheetId }, "", "#" + sheetId);
      else history.pushState({ nobiSheet: sheetId }, "", "#" + sheetId);
    } catch (e) {}
    showSheetUI(sheetId);
  }

  function closeSheet() {
    if (!state.activeSheet) {
      if (window.scrollY > 0) window.scrollTo(0, 0);
      return;
    }
    showSheetUI(null);
    if (window.location.hash) {
      try { history.replaceState({ nobiSheet: null }, "", window.location.pathname + window.location.search); } catch (e) {}
    }
  }

  window.addEventListener("popstate", function (ev) {
    var st = ev && ev.state && ev.state.nobiSheet;
    var target = (st && SHEET_TITLES[st]) ? st : null;
    if (state.activeSheet !== target) showSheetUI(target);
  });

  document.querySelectorAll("[data-open-sheet]").forEach(function (el) {
    el.addEventListener("click", function () {
      openSheet(el.getAttribute("data-open-sheet"));
    });
  });
  if (dom.navBtns) {
    dom.navBtns.forEach(function (btn) {
      btn.addEventListener("click", function () {
        openSheet(btn.getAttribute("data-nav"));
      });
    });
  }

  var storeQueue = Promise.resolve();
  function execStoreCmd(cmd, timeoutMs) {
    var next = storeQueue.then(function () {
      return ksuExecDeferred(cmd, timeoutMs);
    });
    storeQueue = next.then(function () {}, function () {});
    return next;
  }

  // Switches
  function setSwitchState(el, checked) {
    if (!el) return;
    el.checked = !!checked;
    var wrap = el.closest ? el.closest(".m3-switch") : el.parentElement;
    if (wrap && wrap.classList) wrap.classList.toggle("active", !!checked);
  }

  function bindSwitch(el, key, onToggle) {
    if (!el) return;
    el.addEventListener("change", function () {
      var val = el.checked ? "1" : "0";
      setSwitchState(el, el.checked);
      var custom = onToggle ? onToggle(val) : null;
      var cmd = (custom && custom.cmd) ? custom.cmd : ("sh " + STORE + " set " + shq(key) + " " + shq(val));
      var doneMsg = (custom && custom.toast) ? custom.toast : ("Saved " + key);
      if (custom && custom.spinToast) showToast(custom.spinToast, "spin");
      execStoreCmd(cmd, 25000).then(function (r) {
        if (r && r.errno !== 0) {
          showToast("Failed saving " + key, "err");
          logToTerminal("Failed " + key + "=" + val + (r.stderr ? ": " + r.stderr : ""), "err");
        } else {
          showToast(doneMsg);
          logToTerminal((custom && custom.log) ? custom.log : ("Set " + key + "=" + val), "ok");
          if (custom && custom.after) custom.after(val);
        }
      });
    });
  }

  function updateKeyboxModeUI(isCustomLocked) {
    state.customKeybox = !!isCustomLocked;
    if (dom.heroKeyboxName) {
      dom.heroKeyboxName.textContent = isCustomLocked ? "Local Custom Keybox (.xml Locked)" : "Cloud Shield · Every 24h";
    }
    if (dom.badgeShieldStatus) {
      dom.badgeShieldStatus.textContent = isCustomLocked ? "LOCAL LOCKED" : "CLOUD SHIELD";
      dom.badgeShieldStatus.className = "pill " + (isCustomLocked ? "warn" : "ok");
    }
    if (dom.kbCadencePill) {
      dom.kbCadencePill.textContent = isCustomLocked ? "Paused" : "24h Fixed";
      dom.kbCadencePill.className = "pill " + (isCustomLocked ? "warn" : "primary");
    }
    if (dom.kbCadenceDesc) {
      dom.kbCadenceDesc.textContent = isCustomLocked
        ? "24h cloud sync paused while local .xml lock is ON"
        : "Next background check on 24h schedule (with retry backoff)";
    }
    if (dom.bentoSyncMeta) {
      dom.bentoSyncMeta.textContent = isCustomLocked ? "Local Lock · Backup" : "Sync 24h · Backup";
    }
  }

  bindSwitch(dom.swAutoKb, "auto_keybox");
  bindSwitch(dom.swCustomKb, "custom_keybox", function (v) {
    var locked = v === "1";
    updateKeyboxModeUI(locked);
    return {
      toast: locked ? "Custom Local Keybox locked" : "Cloud Sync (24h) unlocked",
      log: "custom_keybox=" + v
    };
  });
  bindSwitch(dom.swAutoFp, "auto_fp", function (v) {
    return v === "1"
      ? { cmd: "sh " + STORE + " set-multi auto_fp 1 custom_pif 0", toast: "Auto Fingerprint Sync enabled", log: "Set auto_fp=1 custom_pif=0" }
      : { toast: "Auto Fingerprint Sync disabled" };
  });
  bindSwitch(dom.swRomBlock, "rom_spoof_block", function () {
    return { toast: "Saved rom_spoof_block (applies on reboot)" };
  });
  bindSwitch(dom.swHideRomMarkers, "hide_rom_markers", function () {
    return { toast: "Saved hide_rom_markers (applies on reboot)" };
  });
  bindSwitch(dom.swSpoofPatchProps, "spoof_patch_props", function (v) {
    return v === "1"
      ? {
          spinToast: "Syncing security_patch props...",
          cmd: "sh " + STORE + " set spoof_patch_props 1 && MODPATH=" + shq(MOD) + " sh " + MOD + "/sync_patch.sh boot",
          toast: "Synced security_patch to system props",
          log: "spoof_patch_props=1 applied live",
          after: function () { runDoctor(); }
        }
      : {
          cmd: "sh " + STORE + " set spoof_patch_props 0 && MODPATH=" + shq(MOD) + " sh " + MOD + "/sync_patch.sh restore",
          toast: "Restored real ROM patch props",
          log: "spoof_patch_props=0 restored original patch props",
          after: function () { runDoctor(); }
        };
  });
  bindSwitch(dom.swLogcatCleanup, "logcat_cleanup", function (v) {
    return v === "1"
      ? {
          cmd: "sh " + STORE + " set logcat_cleanup 1 && MODPATH=" + shq(MOD) + " sh " + MOD + "/logcat_cleanup.sh",
          toast: "Quiet Logcat & Traces active",
          log: "logcat_cleanup=1 enabled & loop started"
        }
      : {
          cmd: "sh " + STORE + " set logcat_cleanup 0 && MODPATH=" + shq(MOD) + " sh " + MOD + "/logcat_cleanup.sh stop",
          toast: "Logcat suppression stopped",
          log: "logcat_cleanup=0 stopped & tags cleared"
        };
  });
  function isMagiskMgr(name) {
    var s = String(name || "").toLowerCase();
    return s.indexOf("magisk") !== -1 || s.indexOf("kitsune") !== -1;
  }
  bindSwitch(dom.swDenylistGms, "denylist_gms", function (v) {
    if (v === "1" && isMagiskMgr(state.rootMgr)) {
      return {
        cmd: "sh " + STORE + " set denylist_gms 1 && sh " + MOD + "/denylist.sh",
        toast: "Magisk DenyList synced",
        log: "denylist_gms=1 synced Magisk DenyList"
      };
    }
    return !isMagiskMgr(state.rootMgr)
      ? { toast: "Saved (Magisk only — no-op on " + state.rootMgr + ")" }
      : null;
  });
  bindSwitch(dom.swStatusInd, "status_indicator", function (v) {
    return v === "1"
      ? {
          cmd: "sh " + STORE + " set status_indicator 1 && MODPATH=" + shq(MOD) + " sh " + MOD + "/status_fetch.sh auto",
          toast: "Manager card badge enabled",
          log: "status_indicator=1 refreshed",
          after: function () { refreshAll(); }
        }
      : {
          cmd: "sh " + STORE + " set status_indicator 0 && MODPATH=" + shq(MOD) + " sh " + MOD + "/status_fetch.sh reset",
          toast: "Manager card badge hidden",
          log: "status_indicator=0 reset description",
          after: function () { refreshAll(); }
        };
  });
  bindSwitch(dom.swBootloopGuard, "bootloop_guard");

  // Spoof Flags
  function renderSpoofFlags() {
    if (!dom.spoofFlagsGrid) return;
    dom.spoofFlagsGrid.querySelectorAll(".flag-chip").forEach(function (btn) {
      var k = btn.getAttribute("data-flag");
      var v = state.spoofFlags[k] || DEFAULT_SPOOF_FLAGS[k] || "0";
      btn.classList.toggle("on", v === "1" || v === "true");
      btn.textContent = k + "=" + v;
    });
  }
  if (dom.spoofFlagsGrid) {
    dom.spoofFlagsGrid.addEventListener("click", function (e) {
      var btn = e.target.closest(".flag-chip");
      if (!btn) return;
      var k = btn.getAttribute("data-flag");
      var cur = state.spoofFlags[k] || "0";
      var next = (cur === "1" || cur === "true") ? "0" : "1";
      state.spoofFlags[k] = next;
      renderSpoofFlags();
      execStoreCmd("sh " + STORE + " spoof-set " + shq(k) + " " + shq(next)).then(function (r) {
        if (r && r.errno !== 0) showToast("Failed saving " + k, "err");
        else logToTerminal("spoof.conf: " + k + "=" + next, "ok");
      });
    });
  }
  if (dom.btnReapplySpoof) {
    dom.btnReapplySpoof.addEventListener("click", function () {
      runAction(dom.btnReapplySpoof, "Applying...", function () {
        showToast("Re-applying spoof flags & restarting GMS...", "spin");
        return ksuExec("sh " + MOD + "/reapply_spoof.sh", 30000).then(function (r) {
          if (r.errno === 0) {
            showToast("Spoof flags applied & GMS recycled");
            logToTerminal("Re-applied spoof.conf and recycled GMS.", "ok");
          } else {
            showToast("Failed to re-apply flags", "err");
          }
        });
      });
    });
  }

  // ASN.1 X.509 Inspector (bounds-checked)
  function parseAsn1Length(bytes, offset) {
    if (!bytes || offset < 0 || offset >= bytes.length) return null;
    var b = bytes[offset];
    if (b < 0x80) {
      if (offset + 1 + b > bytes.length) return null;
      return [b, offset + 1];
    }
    var numBytes = b & 0x7f;
    if (numBytes === 0 || numBytes > 4) return null;
    if (offset + 1 + numBytes > bytes.length) return null;
    var len = 0;
    for (var i = 0; i < numBytes; i++) {
      len = (len * 256) + bytes[offset + 1 + i];
    }
    var contentOff = offset + 1 + numBytes;
    if (len < 0 || len > 0x7fffffff || contentOff + len > bytes.length) return null;
    return [len, contentOff];
  }
  function parseAsn1Time(bytes) {
    try {
      if (!bytes || !bytes.length) return null;
      var str = "";
      for (var i = 0; i < bytes.length; i++) str += String.fromCharCode(bytes[i]);
      var d = null;
      if (/^\d{12}Z$/.test(str)) {
        var yr = parseInt(str.substring(0, 2), 10);
        yr += yr >= 50 ? 1900 : 2000;
        d = new Date(Date.UTC(yr, parseInt(str.substring(2, 4), 10) - 1, parseInt(str.substring(4, 6), 10),
          parseInt(str.substring(6, 8), 10), parseInt(str.substring(8, 10), 10), parseInt(str.substring(10, 12), 10)));
      } else if (/^\d{14}Z$/.test(str)) {
        d = new Date(Date.UTC(parseInt(str.substring(0, 4), 10), parseInt(str.substring(4, 6), 10) - 1,
          parseInt(str.substring(6, 8), 10), parseInt(str.substring(8, 10), 10),
          parseInt(str.substring(10, 12), 10), parseInt(str.substring(12, 14), 10)));
      } else {
        return null;
      }
      return isNaN(d.getTime()) ? null : d;
    } catch (e) { return null; }
  }
  function parseX509Name(bytes) {
    var i = 0, res = {};
    if (!bytes) return res;
    while (i < bytes.length) {
      if (bytes[i] === 0x31) {
        var r1 = parseAsn1Length(bytes, i + 1);
        if (!r1) break;
        var setEnd = r1[1] + r1[0], j = r1[1];
        if (setEnd <= i || setEnd > bytes.length) break;
        while (j < setEnd) {
          if (bytes[j] === 0x30) {
            var r2 = parseAsn1Length(bytes, j + 1);
            if (!r2) break;
            var seqEnd = r2[1] + r2[0];
            if (seqEnd <= j || seqEnd > setEnd) break;
            var k = r2[1];
            if (k < seqEnd && bytes[k] === 0x06) {
              var r3 = parseAsn1Length(bytes, k + 1);
              if (r3 && r3[1] + r3[0] < seqEnd) {
                var oid = bytes.slice(r3[1], r3[1] + r3[0]);
                var vk = r3[1] + r3[0] + 1;
                var r4 = parseAsn1Length(bytes, vk);
                if (r4 && r4[1] + r4[0] <= seqEnd) {
                  var val = "";
                  for (var v = 0; v < r4[0]; v++) val += String.fromCharCode(bytes[r4[1] + v]);
                  if (oid.length === 3 && oid[0] === 0x55 && oid[1] === 0x04) {
                    if (oid[2] === 0x03) res.CN = val;
                    else if (oid[2] === 0x0a) res.O = val;
                    else if (oid[2] === 0x0b) res.OU = val;
                  }
                }
              }
            }
            j = seqEnd;
          } else { j++; }
        }
        i = setEnd;
      } else { i++; }
    }
    return res;
  }
  function inspectKeyboxXml(xmlText) {
    var hasEcdsa = xmlText.indexOf('algorithm="ecdsa"') !== -1 || xmlText.indexOf("BEGIN EC PRIVATE KEY") !== -1;
    var hasRsa = xmlText.indexOf('algorithm="rsa"') !== -1 || xmlText.indexOf("BEGIN RSA PRIVATE KEY") !== -1;
    var certRegex = /-----BEGIN CERTIFICATE-----([A-Za-z0-9+/=\s]+?)-----END CERTIFICATE-----/g;
    var match, certs = [];
    while ((match = certRegex.exec(xmlText)) !== null && certs.length < 16) {
      try {
        var bin = atob(match[1].replace(/\s+/g, ""));
        if (bin.length > 65536) continue;
        var der = new Uint8Array(bin.length);
        for (var n = 0; n < bin.length; n++) der[n] = bin.charCodeAt(n);
        var off = 0;
        if (off >= der.length || der[off++] !== 0x30) continue;
        var rTop = parseAsn1Length(der, off);
        if (!rTop) continue;
        off = rTop[1];
        if (off >= der.length || der[off++] !== 0x30) continue;
        var rTbs = parseAsn1Length(der, off);
        if (!rTbs) continue;
        var tbsEnd = rTbs[1] + rTbs[0];
        off = rTbs[1];
        if (off < tbsEnd && der[off] === 0xa0) {
          var rv = parseAsn1Length(der, off + 1);
          if (!rv) continue;
          off = rv[1] + rv[0];
        }
        var serial = "unknown";
        if (off < tbsEnd && der[off] === 0x02) {
          var rs = parseAsn1Length(der, off + 1);
          if (!rs) continue;
          var hx = "";
          for (var s = 0; s < rs[0]; s++) {
            var b = der[rs[1] + s].toString(16);
            hx += b.length === 1 ? "0" + b : b;
          }
          serial = hx;
          off = rs[1] + rs[0];
        }
        if (off < tbsEnd && der[off] === 0x30) {
          var rg = parseAsn1Length(der, off + 1);
          if (!rg) continue;
          off = rg[1] + rg[0];
        }
        var issuer = {};
        if (off < tbsEnd && der[off] === 0x30) {
          var ri = parseAsn1Length(der, off + 1);
          if (!ri) continue;
          issuer = parseX509Name(der.slice(ri[1], ri[1] + ri[0]));
          off = ri[1] + ri[0];
        }
        var notAfter = null;
        if (off < tbsEnd && der[off] === 0x30) {
          var rval = parseAsn1Length(der, off + 1);
          if (!rval) continue;
          var vc = rval[1], valEnd = rval[1] + rval[0];
          if (vc < valEnd) {
            var rnb = parseAsn1Length(der, vc + 1);
            if (rnb && rnb[1] + rnb[0] < valEnd) {
              vc = rnb[1] + rnb[0];
              var rna = parseAsn1Length(der, vc + 1);
              if (rna && rna[1] + rna[0] <= valEnd) {
                notAfter = parseAsn1Time(der.slice(rna[1], rna[1] + rna[0]));
              }
            }
          }
          off = valEnd;
        }
        var subject = {};
        if (off < tbsEnd && der[off] === 0x30) {
          var rsub = parseAsn1Length(der, off + 1);
          if (rsub) subject = parseX509Name(der.slice(rsub[1], rsub[1] + rsub[0]));
        }
        certs.push({ serial: serial, notAfter: notAfter, issuer: issuer, subject: subject });
      } catch (e) {}
    }
    if (!certs.length) return null;
    var earliest = certs[0];
    for (var c = 1; c < certs.length; c++) {
      if (certs[c].notAfter && (!earliest.notAfter || certs[c].notAfter < earliest.notAfter)) earliest = certs[c];
    }
    var hasExpiry = !!(earliest.notAfter && !isNaN(earliest.notAfter.getTime()));
    var daysLeft = hasExpiry ? Math.floor((earliest.notAfter.getTime() - Date.now()) / 86400000) : null;
    return {
      hasEcdsa: hasEcdsa,
      hasRsa: hasRsa,
      certCount: certs.length,
      serials: certs.map(function (c) { return c.serial; }).filter(function (s) { return s && s !== "unknown"; }),
      leaf: earliest,
      root: certs[certs.length - 1],
      daysLeft: daysLeft,
      isExpired: hasExpiry && daysLeft < 0,
      isNearExpiry: hasExpiry && daysLeft >= 0 && daysLeft <= 3
    };
  }

  function applyCertCardStatus(level) {
    if (!dom.cardKeyboxCertHealth) return;
    dom.cardKeyboxCertHealth.classList.toggle("ok-state", level === "ok");
    dom.cardKeyboxCertHealth.classList.toggle("warn-state", level === "warn");
    dom.cardKeyboxCertHealth.classList.toggle("err-state", level === "err");
  }

  function updateCertUI(info, diskCertSig) {
    if (!info) return null;
    state.kbExpiryState = info.isExpired ? "err" : (info.isNearExpiry ? "warn" : "ok");
    applyCertCardStatus(state.kbExpiryState);
    if (dom.tagCertEcdsa) dom.tagCertEcdsa.style.display = info.hasEcdsa ? "inline-flex" : "none";
    if (dom.tagCertRsa) dom.tagCertRsa.style.display = info.hasRsa ? "inline-flex" : "none";
    if (dom.tagCertCount) dom.tagCertCount.textContent = info.certCount + " Certs";

    var sub = (info.leaf.subject && (info.leaf.subject.CN || info.leaf.subject.OU)) || "Android Keystore Attestation";
    var iss = (info.root.issuer && (info.root.issuer.CN || info.root.issuer.O)) || "Google Hardware Attestation";
    if (dom.lblCertSubject) dom.lblCertSubject.textContent = "Subject: " + sub;
    if (dom.lblCertRoot) dom.lblCertRoot.textContent = "Root: " + iss;
    if (dom.lblCertSerial && info.leaf.serial) dom.lblCertSerial.textContent = "Serial: #" + info.leaf.serial;

    var syncPromise = null;
    state._certWrite = false;
    if (info.leaf.notAfter) {
      var d = info.leaf.notAfter;
      var dateStr = d.getUTCFullYear() + "-" + String(d.getUTCMonth() + 1).padStart(2, "0") + "-" + String(d.getUTCDate()).padStart(2, "0");
      if (dom.lblCertNotAfter) dom.lblCertNotAfter.textContent = "Expires: " + dateStr + " (" + info.daysLeft + "d)";
      var serialStr = (info.serials || []).join(",");
      var certSig = info.daysLeft + "|" + dateStr + "|" + serialStr;
      if (diskCertSig && diskCertSig === certSig) state.lastSyncedCertSig = certSig;
      if (state.lastSyncedCertSig !== certSig) {
        state.lastSyncedCertSig = certSig;
        state._certWrite = true;
        syncPromise = execStoreCmd("sh " + STORE + " state-set-multi keybox_days_left " + shq(info.daysLeft) +
          " keybox_expiry " + shq(dateStr) +
          (serialStr ? " keybox_serials " + shq(serialStr) : "") +
          " && sh " + MOD + "/status_fetch.sh auto", 20000);
      }
    }
    if (dom.badgeCertExpires) {
      dom.badgeCertExpires.className = "pill " + (info.isExpired ? "err" : (info.isNearExpiry ? "warn" : (info.daysLeft === null ? "muted" : "ok")));
      dom.badgeCertExpires.textContent = info.isExpired ? "Expired" : (info.daysLeft === null ? "Unknown" : (info.daysLeft + "d left"));
    }
    if (dom.lblCertHealthTitle) {
      dom.lblCertHealthTitle.textContent = info.isExpired ? "Certificate Expired" : (info.isNearExpiry ? "Expiring Soon" : (info.daysLeft === null ? "Certificate Chain (Expiry Unknown)" : "Certificate Chain Valid"));
    }
    if (dom.lblCertWarning) {
      if (info.isExpired) {
        dom.lblCertWarning.style.display = "block";
        dom.lblCertWarning.style.color = "var(--nobi-error)";
        dom.lblCertWarning.textContent = "Active keybox is expired — sync or import a fresh keybox.";
      } else if (info.isNearExpiry) {
        dom.lblCertWarning.style.display = "block";
        dom.lblCertWarning.style.color = "var(--warn)";
        dom.lblCertWarning.textContent = "Keybox expires in " + info.daysLeft + " days.";
      } else {
        dom.lblCertWarning.style.display = "none";
      }
    }
    return syncPromise;
  }

  function resetCertUI() {
    state.kbExpiryState = "err";
    applyCertCardStatus("err");
    if (dom.tagCertEcdsa) dom.tagCertEcdsa.style.display = "none";
    if (dom.tagCertRsa) dom.tagCertRsa.style.display = "none";
    if (dom.tagCertCount) dom.tagCertCount.textContent = "0 Certs";
    if (dom.lblCertHealthTitle) dom.lblCertHealthTitle.textContent = "No Keybox Active";
    if (dom.lblCertSubject) dom.lblCertSubject.textContent = "Sync Cloud Keybox or import .xml file";
    if (dom.lblCertNotAfter) dom.lblCertNotAfter.textContent = "—";
    if (dom.lblCertRoot) dom.lblCertRoot.textContent = "—";
    if (dom.lblCertSerial) dom.lblCertSerial.textContent = "—";
    if (dom.badgeCertExpires) {
      dom.badgeCertExpires.className = "pill err";
      dom.badgeCertExpires.textContent = "Missing";
    }
    if (dom.lblCertWarning) {
      dom.lblCertWarning.style.display = "block";
      dom.lblCertWarning.style.color = "var(--nobi-error)";
      dom.lblCertWarning.textContent = "No active keybox.xml found — tap Sync Cloud Keybox Now or import a .xml file.";
    }
  }

  function updateIntervalUI() {
    updateKeyboxModeUI(state.customKeybox);
  }

  function updateVerdictUI(descLine) {
    var isRevoked = descLine.indexOf("REVOKED") !== -1;
    var isErr = isRevoked || descLine.indexOf("🔴") !== -1 || descLine.indexOf("FAILED") !== -1 || descLine.indexOf("EXPIRED") !== -1;
    var isWarn = !isErr && (descLine.indexOf("🟡") !== -1 || descLine.indexOf("WARNING") !== -1);

    if (dom.heroCard) {
      dom.heroCard.classList.toggle("ok-state", !isErr && !isWarn);
      dom.heroCard.classList.toggle("err-state", isErr);
      dom.heroCard.classList.toggle("warn-state", !isErr && isWarn);
    }
    if (dom.heroVerdictBadge) {
      dom.heroVerdictBadge.className = "pill " + (isErr ? "err" : (isWarn ? "warn" : "ok"));
      dom.heroVerdictBadge.textContent = isRevoked ? "KEYBOX REVOKED" : (isErr ? "ACTION NEEDED" : (isWarn ? "EXPIRING SOON" : "STRONG PASS"));
    }
    if (dom.heroStatusText) {
      dom.heroStatusText.textContent = isRevoked ? "Keybox Revoked in CRL" : (isErr ? "Attestation Blocked" : (isWarn ? "Keybox Expiring Soon" : "Hardware Attestation Active"));
    }
    if (dom.heroEngineDesc) {
      var cleanDesc = descLine.replace(/^description=/, "").replace(/^[🟢🟡🔴🛡️\s]*\[[A-Z ]+\]\s*·\s*/, "");
      dom.heroEngineDesc.textContent = cleanDesc || "Keybox & TEE interceptor active";
    }
    if (dom.tierBoxBasic) dom.tierBoxBasic.className = "tier-box" + (isErr ? " err" : "");
    if (dom.tierBoxDevice) dom.tierBoxDevice.className = "tier-box" + (isErr ? " err" : "");
    if (dom.tierBoxStrong) dom.tierBoxStrong.className = "tier-box " + (isErr ? "err" : (isWarn ? "warn strong" : "strong"));
  }

  function hydratePifFields(rawProp) {
    var fields = {};
    rawProp.split("\n").forEach(function (line) {
      line = line.trim();
      if (!line || line.charAt(0) === "#") return;
      var idx = line.indexOf("=");
      if (idx === -1) return;
      fields[line.substring(0, idx).trim()] = line.substring(idx + 1).trim();
    });
    if (dom.pifMfgInput && fields.MANUFACTURER) dom.pifMfgInput.value = fields.MANUFACTURER;
    if (dom.pifModelInput && fields.MODEL) dom.pifModelInput.value = fields.MODEL;
    if (dom.pifProductInput && fields.PRODUCT) dom.pifProductInput.value = fields.PRODUCT;
    if (dom.pifDeviceInput && fields.DEVICE) dom.pifDeviceInput.value = fields.DEVICE;
    if (dom.pifFpInput && fields.FINGERPRINT) dom.pifFpInput.value = fields.FINGERPRINT;
    if (dom.pifPatchInput && fields.SECURITY_PATCH) dom.pifPatchInput.value = fields.SECURITY_PATCH;
    if (dom.pifSdkInput && fields.DEVICE_INITIAL_SDK_INT) dom.pifSdkInput.value = fields.DEVICE_INITIAL_SDK_INT;

    var patch = fields.SECURITY_PATCH || fields["*.security_patch"] || "";
    var sdkNum = parseInt(fields.DEVICE_INITIAL_SDK_INT || "0", 10);
    var sdkTag = (fields.DEVICE === "tangorpro") ? " · STRONG-ready" : (sdkNum ? (sdkNum <= 32 ? " · SDK " + sdkNum : " · DEVICE-tier (SDK " + sdkNum + ")") : "");
    if (dom.bentoPatchPill && patch) dom.bentoPatchPill.textContent = patch;
    if (dom.bentoModelVal && fields.MODEL) dom.bentoModelVal.textContent = fields.MODEL;
    if (dom.tagOnlineStatus && fields.DEVICE) dom.tagOnlineStatus.textContent = fields.DEVICE + (sdkNum ? " (SDK " + sdkNum + ")" : "");
    if (dom.heroSpoofModel && (fields.MODEL || fields.PRODUCT)) {
      dom.heroSpoofModel.textContent = (fields.MANUFACTURER ? fields.MANUFACTURER + " " : "") + (fields.MODEL || "") + (fields.PRODUCT ? " (" + fields.PRODUCT + ")" : "") + sdkTag;
    }
  }

  function applyHeroVerdict() {
    var effective = state.doctorKbErr || state.lastDescLine || "";
    if (effective) updateVerdictUI(effective);
  }

  function loadAllState(seq) {
    var kbStripAwk = 'awk \'BEGIN{pk=0;pem=0} {lo=tolower($0); if(pk){if(lo~/<\\/privatekey>/) pk=0; next} if(lo~/<privatekey[^>]*>/){if(match($0, /algorithm="[^"]+"/)) print substr($0, RSTART, RLENGTH); if(lo!~/<\\/privatekey>/) pk=1; next} if(pem){if($0~/-----END [A-Z0-9 ]*PRIVATE KEY-----/) pem=0; next} if($0~/-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----/){if($0!~/-----END [A-Z0-9 ]*PRIVATE KEY-----/) pem=1; next} print}\' ' + KEYBOX + ' 2>/dev/null';
    var cmd = [
      '_man=$(getprop ro.product.manufacturer 2>/dev/null); [ -n "$_man" ] || _man=$(getprop ro.product.vendor.manufacturer 2>/dev/null); [ -n "$_man" ] || _man=$(getprop ro.product.brand 2>/dev/null); echo "DEV_MAN=$_man"',
      '_mdl=$(getprop ro.product.model 2>/dev/null); [ -n "$_mdl" ] || _mdl=$(getprop ro.product.vendor.model 2>/dev/null); [ -n "$_mdl" ] || _mdl=$(getprop ro.product.device 2>/dev/null); echo "DEV_MDL=$_mdl"',
      '_mkt=$(getprop ro.product.marketname 2>/dev/null); [ -n "$_mkt" ] || _mkt=$(getprop ro.product.vendor.marketname 2>/dev/null); [ -n "$_mkt" ] || _mkt=$(getprop ro.product.odm.marketname 2>/dev/null); [ -n "$_mkt" ] || _mkt=$(getprop ro.config.marketing_name 2>/dev/null); [ -n "$_mkt" ] || _mkt=$(getprop ro.vendor.oplus.market.name 2>/dev/null); [ -n "$_mkt" ] || _mkt=$(getprop ro.vendor.oplus.market.enname 2>/dev/null); [ -n "$_mkt" ] || _mkt=$(getprop ro.vivo.market.name 2>/dev/null); echo "DEV_MKT=$_mkt"',
      '_rel=$(getprop ro.build.version.release 2>/dev/null); _sdk=$(getprop ro.build.version.sdk 2>/dev/null); echo "DEV_REL=$_rel"; echo "DEV_SDK=$_sdk"',
      '_pkgs=$(pm list packages 2>/dev/null | sed "s/^package://" | tr "A-Z" "a-z"); _ksu_name() { _kb=""; [ -x /data/adb/ksud ] && _kb=/data/adb/ksud; [ -z "$_kb" ] && [ -x /data/adb/ksu/bin/ksud ] && _kb=/data/adb/ksu/bin/ksud; [ -z "$_kb" ] && _kb=$(command -v ksud 2>/dev/null || true); _kv=$([ -n "$_kb" ] && { "$_kb" -V 2>&1 || "$_kb" --version 2>&1 || true; }); _kv=$(printf "%s %s %s" "$_kv" "${KSU_VARIANT:-}" "${KSU_VER:-}" | tr "A-Z" "a-z"); case "$_kv" in *sukisu*nova*) echo "SukiSU Nova" ;; *sukisu*ultra*) echo "SukiSU Ultra" ;; *sukisu*) echo "SukiSU" ;; *next*|*ksun*) echo "KernelSU-Next" ;; *wildksu*|*wild*) echo "WildKSU" ;; *kowsu*) echo "KowSU" ;; *yukisu*) echo "YukiSU" ;; *rksu*) echo "RKSU" ;; *mksu*) echo "MKSU" ;; *) case " $_pkgs " in *com.sukisu.nova*) echo "SukiSU Nova" ;; *com.sukisu.ultra*) echo "SukiSU Ultra" ;; *com.sukisu.*|*com.shirkneko.sukisu*) echo "SukiSU" ;; *com.rifsxd.ksunext*) echo "KernelSU-Next" ;; *org.kowx712.kowsu*) echo "KowSU" ;; *wildksu*) echo "WildKSU" ;; *yukisu*) echo "YukiSU" ;; *) echo "KernelSU" ;; esac ;; esac; }; _ap_name() { _ab=""; [ -x /data/adb/apd ] && _ab=/data/adb/apd; [ -z "$_ab" ] && [ -x /data/adb/ap/bin/apd ] && _ab=/data/adb/ap/bin/apd; [ -z "$_ab" ] && _ab=$(command -v apd 2>/dev/null || true); _av=$([ -n "$_ab" ] && { "$_ab" -V 2>&1 || true; }); _av=$(printf "%s %s" "$_av" "${APATCH_VER:-}" | tr "A-Z" "a-z"); case "$_av" in *folk*) echo "FolkPatch" ;; *next*) echo "APatch Next" ;; *) case " $_pkgs " in *folkpatch*) echo "FolkPatch" ;; *apatch.next*) echo "APatch Next" ;; *) echo "APatch" ;; esac ;; esac; }; _mg_name() { _mv=$(command -v magisk >/dev/null 2>&1 && magisk -v 2>&1 || true); _mv=$(printf "%s %s" "$_mv" "${MAGISK_VER:-}" | tr "A-Z" "a-z"); case "$_mv" in *kitsune*) echo "Kitsune Mask" ;; *delta*) echo "Magisk Delta" ;; *alpha*) echo "Magisk Alpha" ;; *) case " $_pkgs " in *io.github.huskydg.magisk*) echo "Kitsune Mask" ;; *io.github.vvb2060.magisk*) echo "Magisk Alpha" ;; *) echo "Magisk" ;; esac ;; esac; }',
      'if [ "${KSU:-}" = "true" ]; then echo "ROOT_MGR=$(_ksu_name)"; elif [ "${APATCH:-}" = "true" ]; then echo "ROOT_MGR=$(_ap_name)"; elif pidof magiskd >/dev/null 2>&1 || [ -n "${MAGISK_VER:-}" ]; then echo "ROOT_MGR=$(_mg_name)"; elif [ -x /data/adb/ksud ] || [ -x /data/adb/ksu/bin/ksud ]; then echo "ROOT_MGR=$(_ksu_name)"; elif [ -x /data/adb/apd ] || [ -x /data/adb/ap/bin/apd ]; then echo "ROOT_MGR=$(_ap_name)"; elif command -v magisk >/dev/null 2>&1 || [ -x /data/adb/magisk/busybox ]; then echo "ROOT_MGR=$(_mg_name)"; elif [ -d /data/adb/ksu ]; then echo "ROOT_MGR=$(_ksu_name)"; elif [ -d /data/adb/ap ]; then echo "ROOT_MGR=$(_ap_name)"; elif [ -d /data/adb/magisk ]; then echo "ROOT_MGR=$(_mg_name)"; else echo "ROOT_MGR=Root"; fi',
      'grep -m1 "^ATTEST_NAME=" ' + MOD + '/attest.sh 2>/dev/null || echo "ATTEST_NAME=TEESimulator-RS"',
      'grep -E "^(version|description)=" ' + MOD + '/module.prop 2>/dev/null',
      'echo "TGT_COUNT=$(grep -cvE "^[[:space:]]*(#|\\[|$)" ' + CFG + '/target.txt 2>/dev/null || echo 0)"',
      'sh ' + STORE + ' dump 2>/dev/null',
      'cat ' + CFG + '/nobi/state 2>/dev/null',
      '[ -s ' + KEYBOX + ' ] && stat -c "KBMETA=%s bytes" ' + KEYBOX + ' 2>/dev/null || echo "KBMETA=None"',
      'echo; echo "===SPOOF_CONF==="',
      'cat ' + CFG + '/nobi/spoof.conf 2>/dev/null',
      'echo; echo "===ACTIVE_PIF==="',
      'for f in ' + MOD + '/custom.pif.prop ' + MOD + '/pif.prop ' + CFG + '/custom.pif.prop ' + CFG + '/pif.prop; do [ -s "$f" ] && { cat "$f"; break; }; done',
      'echo; echo "===KEYBOX_XML==="',
      '[ -f ' + KEYBOX + ' ] && ' + kbStripAwk
    ].join("; ");

    return ksuExec(cmd, 20000).then(function (r) {
      if (typeof seq === "number" && seq !== state.refreshSeq) return null;
      var out = r.stdout || "";
      var kbParts = out.split("===KEYBOX_XML===");
      var beforeKb = kbParts[0] || "", xmlPart = (kbParts[1] || "").trim();
      var pifParts = beforeKb.split("===ACTIVE_PIF===");
      var beforePif = pifParts[0] || "", pifPart = (pifParts[1] || "").trim();
      var spoofParts = beforePif.split("===SPOOF_CONF===");
      var metaPart = spoofParts[0] || "", spoofPart = (spoofParts[1] || "").trim();

      var devMan = "", devMdl = "", devMkt = "", devRel = "", devSdk = "", rootMgr = "Root";
      var kbStDays = "", kbStExp = "", kbStSerials = "";
      metaPart.split("\n").forEach(function (line) {
        line = line.trim();
        if (!line) return;
        var idx = line.indexOf("=");
        if (idx === -1) return;
        var k = line.substring(0, idx).trim();
        var v = line.substring(idx + 1).trim().replace(/^"|"$/g, "");
        switch (k) {
          case "DEV_MAN": devMan = v; break;
          case "DEV_MDL": devMdl = v; break;
          case "DEV_MKT": devMkt = v; break;
          case "DEV_REL": devRel = v; break;
          case "DEV_SDK": devSdk = v; break;
          case "ROOT_MGR": rootMgr = v; break;
          case "keybox_days_left": kbStDays = v; break;
          case "keybox_expiry": kbStExp = v; break;
          case "keybox_serials": kbStSerials = v; break;
          case "ATTEST_NAME": if (dom.heroEngineBadge && v) dom.heroEngineBadge.textContent = v; break;
          case "version": if (dom.appVersion && v) dom.appVersion.textContent = v; break;
          case "description": state.lastDescLine = v; applyHeroVerdict(); break;
          case "TGT_COUNT":
            if (dom.tileTagApps) dom.tileTagApps.textContent = v + " Active";
            if (dom.targetCountBadge) dom.targetCountBadge.textContent = v + " Active";
            break;
          case "pif_model":
            state.pifModel = v;
            if (dom.bentoModelVal && v) dom.bentoModelVal.textContent = v;
            break;
          case "pif_name":
            state.pifName = v;
            if (dom.bentoProfileSrc && v) dom.bentoProfileSrc.textContent = v;
            break;
          case "interval_sec":
            state.intervalSec = v || "86400";
            break;
          case "auto_keybox": setSwitchState(dom.swAutoKb, v !== "0"); break;
          case "custom_keybox":
            state.customKeybox = (v === "1");
            setSwitchState(dom.swCustomKb, state.customKeybox);
            break;
          case "status_indicator": setSwitchState(dom.swStatusInd, v !== "0"); break;
          case "rom_spoof_block": setSwitchState(dom.swRomBlock, v !== "0"); break;
          case "auto_fp": setSwitchState(dom.swAutoFp, v === "1"); break;
          case "hide_rom_markers": setSwitchState(dom.swHideRomMarkers, v === "1"); break;
          case "spoof_patch_props": setSwitchState(dom.swSpoofPatchProps, v === "1"); break;
          case "logcat_cleanup": setSwitchState(dom.swLogcatCleanup, v !== "0"); break;
          case "denylist_gms": setSwitchState(dom.swDenylistGms, v !== "0"); break;
          case "bootloop_guard": setSwitchState(dom.swBootloopGuard, v !== "0"); break;
          case "patch_system": if (dom.patchSystemInput) dom.patchSystemInput.value = v; break;
          case "patch_vendor": if (dom.patchVendorInput) dom.patchVendorInput.value = v; break;
          case "patch_boot": if (dom.patchBootInput) dom.patchBootInput.value = v; break;
          case "KBMETA": if (dom.lblKeyboxMeta) dom.lblKeyboxMeta.textContent = v === "None" ? "No keybox.xml found" : "Active · " + v; break;
        }
      });

      state.rootMgr = rootMgr;
      if (dom.descDenylistGms) {
        dom.descDenylistGms.textContent = isMagiskMgr(rootMgr)
          ? "Add GMS entries when enforcement is OFF"
          : ("Magisk only · " + rootMgr + " active (use Manager UMount)");
      }
      if (dom.deviceSubtitle) {
        var devName = devMkt || ((devMan && devMdl && devMdl.toLowerCase().indexOf(devMan.toLowerCase()) === 0)
          ? devMdl
          : ((devMan || devMdl) ? (devMan + " " + devMdl).trim() : "Android Device"));
        var androidVer = devRel ? ("Android " + devRel) : (devSdk ? ("API " + devSdk) : "");
        dom.deviceSubtitle.textContent = devName + (androidVer ? " · " + androidVer : "") + " · " + rootMgr;
      }
      updateIntervalUI();

      state.spoofFlags = Object.assign({}, DEFAULT_SPOOF_FLAGS);
      spoofPart.split("\n").forEach(function (line) {
        var idx = line.indexOf("=");
        if (idx === -1) return;
        var fk = line.substring(0, idx).trim(), fv = line.substring(idx + 1).trim();
        if (SPOOF_KEYS.indexOf(fk) !== -1) state.spoofFlags[fk] = fv;
      });
      renderSpoofFlags();
      if (pifPart) hydratePifFields(pifPart);
      if (xmlPart && xmlPart.indexOf("-----BEGIN CERTIFICATE-----") !== -1) {
        var diskCertSig = (kbStDays !== "" && kbStExp) ? (kbStDays + "|" + kbStExp + "|" + kbStSerials) : "";
        if (xmlPart !== state.lastParsedXml) {
          state.lastParsedXml = xmlPart;
          var certInfo = inspectKeyboxXml(xmlPart);
          if (certInfo) return updateCertUI(certInfo, diskCertSig);
          resetCertUI();
        }
      } else {
        state.lastParsedXml = "";
        resetCertUI();
      }
      return null;
    });
  }

  function refreshAll() {
    var seq = ++state.refreshSeq;
    state._certWrite = false;
    setLinearBusy(true);
    return Promise.all([loadAllState(seq), runDoctor(seq)]).then(function () {
      if (state._certWrite && seq === state.refreshSeq) {
        state._certWrite = false;
        var seq2 = ++state.refreshSeq;
        return Promise.all([loadAllState(seq2), runDoctor(seq2)]);
      }
    }).then(
      function (res) { if (seq === state.refreshSeq || !state._certWrite) setLinearBusy(false); return res; },
      function (err) { setLinearBusy(false); throw err; }
    );
  }

  // Live Pipeline Health (Doctor) & CRL
  function setHealthCell(el, text, level) {
    if (!el) return;
    el.textContent = text;
    el.className = "health-v" + (level === "err" ? " err" : (level === "warn" ? " warn" : ""));
  }

  function runDoctor(seq) {
    return ksuExec("sh " + MOD + "/doctor.sh", 15000).then(function (r) {
      if (typeof seq === "number" && seq !== state.refreshSeq) return;
      var d = null;
      try { d = JSON.parse((r.stdout || "").trim()); } catch (e) {}
      if (!d) return;

      var issues = [];
      var seOk = d.selinux === "Enforcing";
      setHealthCell(dom.docSelinux, d.selinux || "?", seOk ? "ok" : "err");
      if (!seOk) issues.push({ text: "SELinux is " + (d.selinux || "unknown") + " (must be Enforcing).", level: "err" });

      var bootOk = d.boot_verified === "green" && d.boot_locked === "locked" && d.vbmeta_digest_ok;
      setHealthCell(dom.docBoot, bootOk ? "green/ok" : (d.boot_verified || "check"), bootOk ? "ok" : "warn");
      if (!bootOk) issues.push({ text: "Boot state (" + (d.boot_verified || "?") + "/" + (d.boot_locked || "?") + ") or vbmeta digest incomplete.", level: "warn", fix: "boot", label: "Fix Boot" });

      var ksProc = d.keystore_proc || "keystore2";
      if (dom.docKeystoreLbl) dom.docKeystoreLbl.textContent = ksProc;
      setHealthCell(dom.docKeystore, d.keystore2_injected ? ("ok (" + d.keystore2_pid + ")") : "NOT HOOKED", d.keystore2_injected ? "ok" : "err");
      if (!d.keystore2_injected) issues.push({ text: ksProc + " is not hooked (ptrace_scope=" + d.ptrace_scope + ").", level: "err", fix: "tee", label: "Restart TEE" });

      var teeOk = !!d.tee_alive && !!d.aswatcher_alive;
      setHealthCell(dom.docTee, teeOk ? "2 alive" : (d.tee_alive ? "no watch" : "TEE down"), teeOk ? "ok" : (d.tee_alive ? "warn" : "err"));
      if (!d.tee_alive) issues.push({ text: "TEE attestation daemon is not running.", level: "err", fix: "tee", label: "Start TEE" });
      else if (!d.aswatcher_alive) issues.push({ text: "aswatcher monitor daemon is stopped.", level: "warn", fix: "aswatcher", label: "Start Watch" });

      setHealthCell(dom.docPatch, d.patch_sync ? (d.patch_txt || "synced") : "mismatch", d.patch_sync ? "ok" : "warn");
      if (!d.patch_sync) issues.push({ text: "security_patch.txt (" + (d.patch_txt || "none") + ") != PIF (" + (d.patch_pif || "none") + ").", level: "warn", fix: "patch", label: "Sync Patch" });

      if (d.keybox_revoked) {
        setHealthCell(dom.docCrl, "REVOKED", "err");
        issues.push({
          text: "Active keybox revoked (" + (d.keybox_revoked_reason || "CRL") + ")" + (d.has_backup_keybox ? " — backup available." : "."),
          level: "err",
          fix: "keybox",
          label: d.has_backup_keybox ? "Rotate Backup" : "Recover Keybox"
        });
      } else if (!d.keybox_valid) {
        setHealthCell(dom.docCrl, "invalid", "err");
        issues.push({ text: "No valid complete keybox.xml found.", level: "err", fix: "keybox", label: "Fix Keybox" });
      } else if (d.keybox_expired) {
        setHealthCell(dom.docCrl, "EXPIRED", "err");
        issues.push({ text: "Active keybox certificate is expired.", level: "err", fix: "keybox_sync", label: "Sync Keybox" });
      } else if (!d.keybox_crl_checked) {
        setHealthCell(dom.docCrl, "unchecked", "warn");
        issues.push({ text: "Keybox CRL status not yet checked live.", level: "warn", fix: "crl", label: "Check CRL" });
      } else {
        setHealthCell(dom.docCrl, "clean", "ok");
      }

      if (d.conflicts > 0) {
        issues.push({ text: d.conflicts + " active conflicting module(s) detected.", level: "err", fix: "conflicts", label: "Disable" });
      }
      if (d.auto_disabled || d.last_crash_cause) {
        issues.push({
          text: (d.auto_disabled ? "Bootloop Guard tripped: " : "Prior boot crash: ") + (d.last_crash_cause || ("stage " + (d.last_crash_stage || "unknown"))) + " — Export Logs & attach on GitHub.",
          level: d.auto_disabled ? "err" : "warn",
          fix: "clear_guard",
          label: "Clear Guard"
        });
      }

      var kbHasErr = !!(d.keybox_revoked || !d.keybox_valid || d.keybox_expired);
      if (kbHasErr) {
        applyCertCardStatus("err");
      } else if (state.kbExpiryState) {
        applyCertCardStatus(state.kbExpiryState);
      }
      state.doctorKbErr = kbHasErr ? (d.keybox_revoked ? "REVOKED" : (d.keybox_expired ? "EXPIRED" : "FAILED")) : "";
      applyHeroVerdict();
      if (dom.launchKeybox) dom.launchKeybox.classList.toggle("err-border", kbHasErr);
      if (dom.cardPipelineHealth) dom.cardPipelineHealth.classList.toggle("err-border", !!(kbHasErr || !d.keystore2_injected || !seOk));
      if (dom.badgeCrlStatus) {
        dom.badgeCrlStatus.textContent = d.keybox_revoked ? "REVOKED" : (!d.keybox_valid ? "INVALID" : (d.keybox_expired ? "EXPIRED" : (d.keybox_crl_checked ? "CRL OK" : "UNCHECKED")));
        dom.badgeCrlStatus.className = "pill " + (kbHasErr ? "err" : (d.keybox_crl_checked ? "ok" : "warn"));
      }
      if (dom.btnRotateBackup) dom.btnRotateBackup.style.opacity = d.has_backup_keybox ? "1" : "0.6";
      if (dom.badgeDoctorSummary) {
        dom.badgeDoctorSummary.textContent = issues.length ? (issues.length + " Issue" + (issues.length > 1 ? "s" : "")) : "6/6 Healthy";
        dom.badgeDoctorSummary.className = "pill " + (issues.length ? ((kbHasErr || !d.keystore2_injected || !seOk || d.conflicts > 0) ? "err" : "warn") : "ok");
      }
      if (dom.docIssuesBox) {
        if (!issues.length) {
          dom.docIssuesBox.style.display = "none";
          dom.docIssuesBox.innerHTML = "";
        } else {
          dom.docIssuesBox.style.display = "flex";
          dom.docIssuesBox.innerHTML = issues.map(function (iss) {
            var btn = iss.fix
              ? ('<button class="chip doc-fix-btn" type="button" data-fix="' + escapeHtml(iss.fix) + '">' + escapeHtml(iss.label || "Fix") + '</button>')
              : "";
            return '<div class="doc-issue ' + (iss.level === "warn" ? "warn" : "") + '"><span class="doc-issue-txt">' + escapeHtml(iss.text) + '</span>' + btn + '</div>';
          }).join("");
        }
      }
    });
  }

  if (dom.docIssuesBox) {
    dom.docIssuesBox.addEventListener("click", function (ev) {
      var btn = ev.target && ev.target.closest ? ev.target.closest(".doc-fix-btn") : null;
      if (!btn) return;
      var action = btn.getAttribute("data-fix");
      if (!action || !/^[a-z0-9_]+$/.test(action)) return;
      runAction(btn, "Fixing...", function () {
        showToast("Applying Doctor fix (" + action + ")...", "spin");
        logToTerminal("Running Doctor auto-fix: " + action + "...", "warn");
        return ksuExec("sh " + MOD + "/doctor_fix.sh " + shq(action), 45000).then(function (r) {
          var msg = (r.stdout || r.stderr || "").trim();
          if (r.errno === 0 && msg.indexOf("ERR:") === -1) {
            showToast(msg.replace(/^OK:\s*/, "") || ("Fixed: " + action));
            logToTerminal(msg || ("Doctor fix succeeded: " + action), "ok");
          } else {
            showToast(msg.replace(/^ERR:\s*/, "") || ("Fix failed: " + action), "err");
            logToTerminal(msg || ("Doctor fix failed: " + action), "err");
          }
          return ksuExec("sh " + MOD + "/status_fetch.sh auto", 15000).then(refreshAll);
        });
      });
    });
  }

  if (dom.btnRunDoctor) {
    dom.btnRunDoctor.addEventListener("click", function () {
      runAction(dom.btnRunDoctor, "...", function () {
        return runDoctor().then(function () { showToast("Pipeline scan complete"); });
      });
    });
  }

  function triggerCrlCheck(btn) {
    runAction(btn, "Checking...", function () {
      showToast("Checking Google CRL...", "spin");
      logToTerminal("Checking active keybox against Google CRL...", "warn");
      return ksuExec("sh " + MOD + "/keybox_crl.sh check --fresh; _rc=$?; sh " + MOD + "/status_fetch.sh auto >/dev/null 2>&1; (exit $_rc)", 35000).then(function (r) {
        var out = r.stdout || "";
        if (out.indexOf("REVOKED=1") !== -1) {
          showToast("Keybox REVOKED in Google CRL", "err");
          logToTerminal("CRL ALERT: " + out.replace(/\n/g, " "), "err");
        } else if (r.errno !== 0 || out.indexOf("ERROR=") !== -1) {
          showToast("CRL check failed (network)", "err");
          logToTerminal("CRL check failed: " + (out || r.stderr || ("exit " + r.errno)), "err");
        } else {
          showToast("Keybox not revoked");
          logToTerminal("CRL check passed: serials clean.", "ok");
        }
        return refreshAll();
      });
    });
  }
  if (dom.btnCheckCrl) dom.btnCheckCrl.addEventListener("click", function () { triggerCrlCheck(dom.btnCheckCrl); });
  if (dom.actQuickCrl) dom.actQuickCrl.addEventListener("click", function () { triggerCrlCheck(dom.actQuickCrl); });

  if (dom.btnRotateBackup) {
    dom.btnRotateBackup.addEventListener("click", function () {
      runAction(dom.btnRotateBackup, "Rotating...", function () {
        showToast("Rotating to backup keybox...", "spin");
        return ksuExec("sh " + MOD + "/keybox_crl.sh rotate", 25000).then(function (r) {
          var out = (r.stdout || "").trim();
          if (r.errno === 0 && out.indexOf("OK:") !== -1) {
            showToast("Rotated to backup keybox");
            logToTerminal(out, "ok");
            return refreshAll();
          }
          showToast(out.replace(/^ERR:\s*/, "") || "No backup keybox", "err");
          logToTerminal(out || r.stderr || "rotate failed", "err");
        });
      });
    });
  }

  // Verify (fast as_killpi) & Flush (deep clean_gms)
  function launchChecker() {
    return ksuExec("sh " + MOD + "/launch_checker.sh", 20000).then(function (r) {
      if ((r.stdout || "").indexOf("LAUNCH:") !== -1 || r.errno === 0) {
        showToast("Opening Play Integrity Checker");
        logToTerminal("Play Integrity Checker launched.", "ok");
      } else {
        showToast("Opening Play Store for Checker", "warn");
      }
    });
  }
  if (dom.btnHeroVerify) {
    dom.btnHeroVerify.addEventListener("click", function () {
      runAction(dom.btnHeroVerify, "Recycling...", function () {
        showToast("Recycling GMS & opening checker...", "spin");
        return ksuExec("sh " + MOD + "/status_fetch.sh manual && sh " + STORE + " as_killpi", 25000)
          .then(refreshAll).then(launchChecker);
      });
    });
  }
  if (dom.btnRefreshStatus) {
    dom.btnRefreshStatus.addEventListener("click", function () {
      runAction(dom.btnRefreshStatus, null, function () {
        showToast("Checking live CRL & status...", "spin");
        return ksuExec("sh " + MOD + "/status_fetch.sh manual && sh " + STORE + " as_killpi", 30000)
          .then(refreshAll).then(function () {
            showToast("Status refreshed");
            logToTerminal("Status refreshed and GMS recycled.", "ok");
          });
      });
    });
  }
  if (dom.actDeepCleanGms) {
    dom.actDeepCleanGms.addEventListener("click", function () {
      runAction(dom.actDeepCleanGms, "Flushing...", function () {
        showToast("Flushing GMS cache...", "spin");
        return ksuExec("sh " + MOD + "/clean_gms.sh", 30000).then(function (r) {
          if (r.errno === 0) {
            showToast("DroidGuard DB & cache wiped");
            logToTerminal("Deep clean complete (dg.db + snet.db wiped).", "ok");
          } else {
            showToast("Flush failed", "err");
          }
        });
      });
    });
  }

  // Keybox Sync, Config & File Picker
  function fetchKeyboxNow(force, toastPrefix) {
    var flag = force ? " --force" : "";
    showToast(toastPrefix ? (toastPrefix + ", syncing...") : "Syncing remote keybox...", "spin");
    return ksuExec("sh " + MOD + "/keybox_fetch.sh" + flag, 75000).then(function (r) {
      var out = (r.stdout || "").trim();
      if (r.errno === 0) {
        showToast(toastPrefix ? (toastPrefix + " & keybox updated") : "Keybox updated");
        logToTerminal(out || "Keybox updated & verified.", "ok");
        return ksuExec("sh " + MOD + "/status_fetch.sh auto").then(refreshAll);
      }
      if (r.errno === 2) {
        var isCustomLock = out.indexOf("custom keybox active") !== -1;
        var is304 = out.indexOf("304") !== -1;
        if (isCustomLock) {
          showToast(toastPrefix ? (toastPrefix + " (Custom Local lock active)") : "Custom Local Keybox Mode is locked", "warn");
          logToTerminal(out || "Custom keybox lock active.", "warn");
        } else {
          showToast(toastPrefix ? (toastPrefix + " (keybox up to date)") : (is304 ? "Keybox unchanged (HTTP 304)" : "Keybox already up to date"));
          logToTerminal(out || "Keybox up to date.", "ok");
        }
        return refreshAll();
      }
      var revGuard = out.indexOf("revoked") !== -1;
      var msg = revGuard
        ? (out.indexOf("preserving") !== -1 ? "Remote keybox revoked — kept local" : "Keybox REVOKED in Google CRL!")
        : (toastPrefix ? (toastPrefix + "; sync failed") : "Keybox sync failed");
      showToast(msg, revGuard ? "warn" : "err");
      logToTerminal(out || r.stderr || "keybox sync failed", "err");
      return ksuExec("sh " + MOD + "/status_fetch.sh auto").then(refreshAll);
    });
  }

  function syncKeybox(btn) {
    runAction(btn, "Syncing...", function () {
      logToTerminal("Checking Cloud Shield keybox...", "warn");
      return fetchKeyboxNow(false, "");
    });
  }
  if (dom.actSyncKeybox) dom.actSyncKeybox.addEventListener("click", function () { syncKeybox(dom.actSyncKeybox); });
  if (dom.btnTriggerKeyboxSync) dom.btnTriggerKeyboxSync.addEventListener("click", function () { syncKeybox(dom.btnTriggerKeyboxSync); });

  var MAX_PICK_BYTES = 512 * 1024;
  function wireFilePicker(inputEl, onText) {
    if (!inputEl) return;
    inputEl.addEventListener("change", function () {
      var file = inputEl.files && inputEl.files[0];
      if (!file) return;
      if (file.size > MAX_PICK_BYTES) {
        showToast("File too large (max 512 KB)", "err");
        inputEl.value = "";
        return;
      }
      var reader = new FileReader();
      reader.onload = function () {
        onText(String(reader.result || ""), file.name);
        inputEl.value = "";
      };
      reader.onerror = function () {
        showToast("Failed to read file", "err");
        inputEl.value = "";
      };
      reader.readAsText(file);
    });
  }

  wireFilePicker(dom.kbFilePicker, function (txt, name) {
    if (dom.kbPasteInput) dom.kbPasteInput.value = txt;
    showToast("Loaded " + name);
  });
  wireFilePicker(dom.perAppKbFilePicker, function (txt, name) {
    if (dom.perAppKbXmlInput) dom.perAppKbXmlInput.value = txt;
    if (dom.perAppKbNameInput && !dom.perAppKbNameInput.value.trim()) dom.perAppKbNameInput.value = name;
    showToast("Loaded " + name);
  });
  wireFilePicker(dom.pifFilePicker, function (txt, name) {
    if (dom.pifRawContainer && dom.pifFormFields && dom.pifRawInput && dom.btnToggleRaw) {
      dom.pifRawContainer.style.display = "block";
      dom.pifFormFields.style.display = "none";
      dom.btnToggleRaw.classList.add("active");
      dom.btnToggleRaw.textContent = "Form Mode";
      dom.pifRawInput.value = txt;
      showToast("Loaded " + name + " (tap Apply)");
    }
  });

  if (dom.btnImportKeyboxXml) {
    dom.btnImportKeyboxXml.addEventListener("click", function () {
      var xml = dom.kbPasteInput ? dom.kbPasteInput.value.trim() : "";
      if (!xml || !/<(?:AndroidAttestation|Keybox)\b/i.test(xml) || xml.indexOf("<PrivateKey") === -1 || xml.indexOf("<Certificate") === -1) {
        showToast("Provide a complete keybox.xml", "err");
        return;
      }
      runAction(dom.btnImportKeyboxXml, "Installing...", function () {
        showToast("Installing custom keybox & checking CRL...", "spin");
        var tmpKb = CFG + "/nobi/tmp/import.keybox.xml";
        var cmd = [
          "mkdir -p " + CFG + "/nobi/tmp",
          "printf '%s\\n' " + shq(xml) + " > " + tmpKb + " && mv -f " + tmpKb + " " + KEYBOX + " && chmod 600 " + KEYBOX + " && echo INSTALL_OK=1",
          "sh " + STORE + " set custom_keybox 1",
          "sh " + STORE + " state-set-multi keybox_revoked 0 keybox_revoked_reason '' keybox_revoked_serial '' keybox_crl_checked '' keybox_days_left '' keybox_expiry '' keybox_serials '' keybox_name 'Custom Local Keybox'",
          "sh " + MOD + "/keybox_crl.sh check --fresh || true",
          "sh " + MOD + "/status_fetch.sh auto >/dev/null 2>&1 || true",
          "[ -f " + MOD + "/attest.sh ] && (. " + MOD + "/attest.sh 2>/dev/null && command -v attest_notify >/dev/null 2>&1 && attest_notify) >/dev/null 2>&1 || true",
          "sh " + STORE + " as_killpi >/dev/null 2>&1 || true"
        ].join(" && ");
        state.lastSyncedCertSig = null;
        state.lastParsedXml = "";
        return ksuExec(cmd, 35000).then(function (r) {
          var out = r.stdout || "";
          if (out.indexOf("INSTALL_OK=1") === -1) {
            showToast("Custom keybox install failed", "err");
            logToTerminal((r.stderr || out || "Custom keybox install failed.").trim(), "err");
            return;
          }
          if (dom.kbPasteInput) dom.kbPasteInput.value = "";
          updateKeyboxModeUI(true);
          if (out.indexOf("REVOKED=1") !== -1) {
            showToast("Custom keybox installed (REVOKED in CRL!)", "err");
            logToTerminal("Custom keybox installed, but CRL reports REVOKED!", "err");
          } else if (out.indexOf("ERROR=") !== -1) {
            showToast("Custom keybox installed (CRL offline)", "warn");
            logToTerminal("Custom keybox installed & locked; CRL check offline.", "warn");
          } else {
            showToast("Custom keybox installed");
            logToTerminal("Custom keybox installed & locked.", "ok");
          }
          return refreshAll();
        });
      });
    });
  }

  // Logs, Backup, Restore & Reset
  function exportLogs(btn) {
    runAction(btn, "Exporting...", function () {
      showToast("Collecting diagnostic logs...", "spin");
      return ksuExec("sh " + MOD + "/collect_logs.sh", 65000).then(function (r) {
        if (r.errno === 0) {
          var outPath = (r.stdout || "").trim().split("\n").pop() || "/sdcard/Nobi_Integrity_Fix-log.txt";
          showToast("Exported: " + outPath.split("/").pop());
          logToTerminal("Diagnostics exported to " + outPath, "ok");
        } else {
          showToast("Log export failed", "err");
          logToTerminal((r.stderr || r.stdout || "Log export failed").trim(), "err");
        }
      });
    });
  }
  if (dom.actCollectLogs) dom.actCollectLogs.addEventListener("click", function () { exportLogs(dom.actCollectLogs); });
  if (dom.btnEngineLogs) dom.btnEngineLogs.addEventListener("click", function () { exportLogs(dom.btnEngineLogs); });
  function askConfirm(message, okLabel) {
    return new Promise(function (resolve) {
      var overlay = document.createElement("div");
      overlay.style.cssText = "position:fixed;inset:0;z-index:9999;background:rgba(0,0,0,0.56);display:flex;align-items:center;justify-content:center;padding:20px;";
      var box = document.createElement("div");
      box.style.cssText = "width:100%;max-width:340px;background:var(--nobi-surface-high,#1e2330);color:var(--nobi-on-surface,#e8eaf0);border:1px solid var(--nobi-outline,rgba(255,255,255,0.14));border-radius:20px;padding:20px;box-shadow:0 16px 40px rgba(0,0,0,0.45);";
      var txt = document.createElement("p");
      txt.style.cssText = "margin:0 0 18px;font-size:14px;line-height:1.45;";
      txt.textContent = message;
      var row = document.createElement("div");
      row.style.cssText = "display:flex;gap:10px;justify-content:flex-end;";
      var btnCancel = document.createElement("button");
      btnCancel.type = "button";
      btnCancel.className = "btn btn-outlined";
      btnCancel.style.width = "auto";
      btnCancel.textContent = "Cancel";
      var btnOk = document.createElement("button");
      btnOk.type = "button";
      btnOk.className = "btn btn-primary";
      btnOk.style.width = "auto";
      btnOk.textContent = okLabel || "Confirm";
      var done = function (val) {
        if (overlay.parentNode) overlay.parentNode.removeChild(overlay);
        resolve(val);
      };
      btnCancel.addEventListener("click", function () { done(false); });
      btnOk.addEventListener("click", function () { done(true); });
      overlay.addEventListener("click", function (ev) { if (ev.target === overlay) done(false); });
      row.appendChild(btnCancel);
      row.appendChild(btnOk);
      box.appendChild(txt);
      box.appendChild(row);
      overlay.appendChild(box);
      document.body.appendChild(overlay);
    });
  }

  if (dom.actJoinTelegram) {
    dom.actJoinTelegram.addEventListener("click", function () {
      var tgUrl = "https://t.me/Nobi_Integrity_Fix";
      runAction(dom.actJoinTelegram, "Opening...", function () {
        if (typeof ksu === "undefined" || !ksu.exec) {
          try { window.open(tgUrl, "_blank", "noopener,noreferrer"); } catch (e) {}
          showToast("Opening @Nobi_Integrity_Fix");
          return;
        }
        var qUrl = shq(tgUrl);
        var cmd = '_out=$(am start --user 0 -a android.intent.action.VIEW -d ' + qUrl + ' 2>&1); _rc=$?; ' +
          'if [ "$_rc" -ne 0 ] || printf "%s" "$_out" | grep -qiE "Error:|Exception|does not exist|unable to resolve"; then ' +
          '_out=$(am start -a android.intent.action.VIEW -d ' + qUrl + ' 2>&1); _rc=$?; fi; ' +
          'printf "%s" "$_out"; ' +
          'if [ "$_rc" -ne 0 ] || printf "%s" "$_out" | grep -qiE "Error:|Exception|does not exist|unable to resolve"; then (exit 1); fi';
        return ksuExec(cmd, 15000).then(function (r) {
          if (r.errno === 0) {
            showToast("Opening @Nobi_Integrity_Fix");
            logToTerminal("Opened Telegram channel: " + tgUrl, "ok");
          } else {
            var opened = null;
            try { opened = window.open(tgUrl, "_blank", "noopener,noreferrer"); } catch (e) {}
            logToTerminal("am start failed: " + ((r.stdout || r.stderr || "").trim() || ("exit " + r.errno)), "warn");
            showToast(opened ? "Opening @Nobi_Integrity_Fix" : "Open t.me/Nobi_Integrity_Fix in Telegram", "warn");
          }
        });
      });
    });
  }

  function loadBackupsList(force) {
    if (!dom.selBackupArchive) return;
    if (state.backupsLoaded && !force) return;
    ksuExecDeferred("sh " + MOD + "/backup_ctl.sh list", 15000).then(function (r) {
      if (r.errno === 0) state.backupsLoaded = true;
      else { showToast("Could not list backups", "err"); return; }
      var list = (r.stdout || "").trim().split("\n").map(function (s) { return s.trim(); }).filter(Boolean);
      dom.selBackupArchive.innerHTML = "";
      if (!list.length) {
        var opt0 = document.createElement("option");
        opt0.value = ""; opt0.textContent = "No backup archives found";
        dom.selBackupArchive.appendChild(opt0);
        return;
      }
      list.forEach(function (path) {
        var opt = document.createElement("option");
        opt.value = path; opt.textContent = path.split("/").pop();
        dom.selBackupArchive.appendChild(opt);
      });
    });
  }
  if (dom.btnBackupConfig) {
    dom.btnBackupConfig.addEventListener("click", function () {
      runAction(dom.btnBackupConfig, "Backing up...", function () {
        showToast("Creating configuration backup...", "spin");
        return ksuExec("sh " + MOD + "/backup_ctl.sh export", 25000).then(function (r) {
          var out = (r.stdout || "").trim().split("\n").pop();
          if (r.errno === 0 && out && out.indexOf("ERR:") === -1) {
            showToast("Backup saved: " + out.split("/").pop());
            logToTerminal("Backup created: " + out, "ok");
            loadBackupsList(true);
          } else {
            showToast("Backup failed", "err");
            logToTerminal("Backup export failed.", "err");
          }
        });
      });
    });
  }
  if (dom.btnRestoreConfig) {
    dom.btnRestoreConfig.addEventListener("click", function () {
      var arc = dom.selBackupArchive ? dom.selBackupArchive.value : "";
      if (!arc) { showToast("No backup selected", "warn"); return; }
      askConfirm("Restore settings and targets from " + arc.split("/").pop() + "?", "Restore").then(function (yes) {
        if (!yes) return;
        runAction(dom.btnRestoreConfig, "Restoring...", function () {
          showToast("Restoring backup archive...", "spin");
          return ksuExec("sh " + MOD + "/backup_ctl.sh restore " + shq(arc), 35000).then(function (r) {
            var out = (r.stdout || "").trim();
            if (r.errno === 0 && out.indexOf("ERR:") === -1) {
              showToast("Backup restored");
              logToTerminal(out, "ok");
              state.targetsLoaded = false;
              state.backupsLoaded = false;
              state.systemPkgsLoaded = false;
              return refreshAll();
            }
            showToast("Restore failed", "err");
            logToTerminal(out || "Backup restore failed.", "err");
          });
        });
      });
    });
  }
  if (dom.btnResetDefaults) {
    dom.btnResetDefaults.addEventListener("click", function () {
      askConfirm("Reset all Nobi settings, spoof.conf overrides, and custom targets to defaults? (Your active keybox.xml is preserved.)", "Reset").then(function (yes) {
        if (!yes) return;
        runAction(dom.btnResetDefaults, "Resetting...", function () {
          showToast("Resetting module defaults...", "spin");
          return ksuExec("sh " + MOD + "/reset_defaults.sh", 30000).then(function (r) {
            if (r.errno === 0) {
              showToast("Reset to defaults");
              logToTerminal("Reset settings to defaults.", "ok");
              state.targetsLoaded = false;
              state.backupsLoaded = false;
              state.systemPkgsLoaded = false;
              return refreshAll();
            }
            showToast("Reset failed", "err");
            logToTerminal((r.stderr || r.stdout || "Reset failed").trim(), "err");
          });
        });
      });
    });
  }

  // Profiles Sheet
  if (dom.btnFetchOnlineProfiles) {
    dom.btnFetchOnlineProfiles.addEventListener("click", function () {
      runAction(dom.btnFetchOnlineProfiles, "Scanning...", function () {
        showToast("Scanning Google Canary builds...", "spin");
        return ksuExec("sh " + MOD + "/profile_ctl.sh online_list", 45000).then(function (r) {
          var devs = (r.stdout || "").trim().split("\n").map(function (s) { return s.trim(); }).filter(Boolean);
          if (devs.length && dom.selOnlineProfile) {
            devs.sort(function (a, b) {
              if (a === "tangorpro") return -1;
              if (b === "tangorpro") return 1;
              return 0;
            });
            dom.selOnlineProfile.innerHTML = "";
            devs.forEach(function (d) {
              var opt = document.createElement("option");
              opt.value = d;
              opt.textContent = DEVICE_LABELS[d] || ("Pixel Canary (" + d + ")");
              if (d === "tangorpro") opt.selected = true;
              dom.selOnlineProfile.appendChild(opt);
            });
            showToast("Loaded " + devs.length + " Canary profiles");
            logToTerminal("Loaded " + devs.length + " online Canary profiles.", "ok");
          } else {
            showToast("Online scan failed", "err");
            logToTerminal("Canary online scan failed.", "err");
          }
        });
      });
    });
  }
  if (dom.btnApplySelectedProfile) {
    dom.btnApplySelectedProfile.addEventListener("click", function () {
      var dev = dom.selOnlineProfile ? dom.selOnlineProfile.value : "";
      if (!dev) return;
      runAction(dom.btnApplySelectedProfile, "Applying...", function () {
        showToast("Pulling " + dev + " OTA profile...", "spin");
        return ksuExec("sh " + MOD + "/profile_ctl.sh online_get " + shq(dev), 60000).then(function (r) {
          if (r.errno === 0) {
            showToast(dev + " applied");
            logToTerminal("Applied Canary profile: " + dev, "ok");
            return refreshAll();
          }
          showToast("Failed to apply " + dev, "err");
          logToTerminal("Failed to apply Canary profile: " + dev, "err");
        });
      });
    });
  }

  function buildFormPifPayload() {
    var mfg = (dom.pifMfgInput ? dom.pifMfgInput.value.trim() : "") || "Google";
    var mdl = (dom.pifModelInput ? dom.pifModelInput.value.trim() : "") || "Pixel Tablet";
    var prod = (dom.pifProductInput ? dom.pifProductInput.value.trim() : "") || "tangorpro_beta";
    var dev = (dom.pifDeviceInput ? dom.pifDeviceInput.value.trim() : "") || "tangorpro";
    var fp = dom.pifFpInput ? dom.pifFpInput.value.trim() : "";
    var patch = (dom.pifPatchInput ? dom.pifPatchInput.value.trim() : "") || "2026-11-05";
    var sdk = (dom.pifSdkInput ? dom.pifSdkInput.value.trim() : "") || "33";
    if (!fp) return "";

    var brand = "google", rel = "17", id = "DP11.261109.008.A1", inc = "17161117", type = "user", tags = "release-keys";
    var fpParts = fp.split(":");
    if (fpParts.length >= 3) {
      var p1 = fpParts[0].split("/");
      if (p1.length >= 3) { brand = p1[0] || brand; prod = p1[1] || prod; dev = p1[2] || dev; }
      var p2 = fpParts[1].split("/");
      if (p2.length >= 3) { rel = p2[0] || rel; id = p2[1] || id; inc = p2[2] || inc; }
      var p3 = fpParts[2].split("/");
      if (p3.length >= 2) { type = p3[0] || type; tags = p3[1] || tags; }
    }
    var sf = state.spoofFlags || DEFAULT_SPOOF_FLAGS;
    return [
      "# Build Fields",
      "MANUFACTURER=" + mfg,
      "MODEL=" + mdl,
      "FINGERPRINT=" + fp,
      "BRAND=" + brand,
      "PRODUCT=" + prod,
      "DEVICE=" + dev,
      "RELEASE=" + rel,
      "ID=" + id,
      "INCREMENTAL=" + inc,
      "TYPE=" + type,
      "TAGS=" + tags,
      "SECURITY_PATCH=" + patch,
      "DEVICE_INITIAL_SDK_INT=" + sdk,
      "",
      "# System Properties",
      "*.build.id=" + id,
      "*.security_patch=" + patch,
      "*api_level=" + sdk,
      "",
      "# Advanced Settings",
      "spoofBuild=" + (sf.spoofBuild || DEFAULT_SPOOF_FLAGS.spoofBuild),
      "spoofProps=" + (sf.spoofProps || DEFAULT_SPOOF_FLAGS.spoofProps),
      "spoofProvider=" + (sf.spoofProvider || DEFAULT_SPOOF_FLAGS.spoofProvider),
      "spoofSignature=" + (sf.spoofSignature || DEFAULT_SPOOF_FLAGS.spoofSignature),
      "spoofVendingFinger=" + (sf.spoofVendingFinger || DEFAULT_SPOOF_FLAGS.spoofVendingFinger),
      "spoofVendingSdk=" + (sf.spoofVendingSdk || DEFAULT_SPOOF_FLAGS.spoofVendingSdk),
      "verboseLogs=0"
    ].join("\n");
  }

  if (dom.btnToggleRaw) {
    dom.btnToggleRaw.addEventListener("click", function () {
      if (!dom.pifRawContainer || !dom.pifFormFields) return;
      var showRaw = dom.pifRawContainer.style.display === "none";
      dom.pifRawContainer.style.display = showRaw ? "block" : "none";
      dom.pifFormFields.style.display = showRaw ? "none" : "flex";
      dom.btnToggleRaw.classList.toggle("active", showRaw);
      dom.btnToggleRaw.textContent = showRaw ? "Form Mode" : "Raw Mode";
      if (showRaw && dom.pifRawInput) {
        var built = buildFormPifPayload();
        if (built) dom.pifRawInput.value = built;
      }
    });
  }
  if (dom.btnResetDefaultPif) {
    dom.btnResetDefaultPif.addEventListener("click", function () {
      if (dom.pifMfgInput) dom.pifMfgInput.value = "Google";
      if (dom.pifModelInput) dom.pifModelInput.value = "Pixel Tablet";
      if (dom.pifProductInput) dom.pifProductInput.value = "tangorpro_beta";
      if (dom.pifDeviceInput) dom.pifDeviceInput.value = "tangorpro";
      if (dom.pifFpInput) dom.pifFpInput.value = "google/tangorpro_beta/tangorpro:17/DP11.261109.008.A1/17161117:user/release-keys";
      if (dom.pifPatchInput) dom.pifPatchInput.value = "2026-11-05";
      if (dom.pifSdkInput) dom.pifSdkInput.value = "33";
      if (dom.pifRawInput) {
        dom.pifRawInput.value = buildFormPifPayload();
      }
      showToast("Filled Pixel Tablet baseline");
    });
  }
  if (dom.btnApplyCustomPif) {
    dom.btnApplyCustomPif.addEventListener("click", function () {
      runAction(dom.btnApplyCustomPif, "Applying...", function () {
        var useRaw = dom.pifRawContainer && dom.pifRawContainer.style.display !== "none";
        var content = useRaw ? (dom.pifRawInput ? dom.pifRawInput.value.trim() : "") : buildFormPifPayload();
        if (!content) { showToast("Enter fingerprint fields first", "warn"); return; }
        showToast("Applying custom fingerprint...", "spin");
        var tmpPath = CFG + "/nobi/tmp/custom_input.pif.prop";
        var cmd = "mkdir -p " + CFG + "/nobi/tmp && printf '%s\\n' " + shq(content) + " > " + tmpPath +
          " && sh " + MOD + "/import_pif.sh " + tmpPath + "; _rc=$?; rm -f " + tmpPath + "; (exit $_rc)";
        return ksuExec(cmd, 30000).then(function (r) {
          if (r.errno === 0 && (r.stdout || "").indexOf("ERR:") === -1) {
            showToast("Fingerprint applied");
            logToTerminal("Imported custom fingerprint & recycled GMS.", "ok");
            return refreshAll();
          }
          showToast("Import failed", "err");
          logToTerminal((r.stdout || r.stderr || "Import failed").trim(), "err");
        });
      });
    });
  }

  function savePartitionPatches(clearAll) {
    var ps = clearAll ? "" : (dom.patchSystemInput ? dom.patchSystemInput.value.trim() : "");
    var pv = clearAll ? "" : (dom.patchVendorInput ? dom.patchVendorInput.value.trim() : "");
    var pb = clearAll ? "" : (dom.patchBootInput ? dom.patchBootInput.value.trim() : "");
    var dateRe = /^\d{4}-\d{2}-\d{2}$/;
    if (!clearAll && ((ps && !dateRe.test(ps)) || (pv && !dateRe.test(pv)) || (pb && !dateRe.test(pb)))) {
      showToast("Use YYYY-MM-DD format for patch dates", "err");
      return Promise.resolve();
    }
    if (clearAll) {
      if (dom.patchSystemInput) dom.patchSystemInput.value = "";
      if (dom.patchVendorInput) dom.patchVendorInput.value = "";
      if (dom.patchBootInput) dom.patchBootInput.value = "";
    }
    var cmd = "sh " + STORE + " set-multi patch_system " + shq(ps) + " patch_vendor " + shq(pv) + " patch_boot " + shq(pb) +
      " && sh " + MOD + "/sync_patch.sh boot";
    return ksuExec(cmd, 20000).then(function (r) {
      if (r.errno === 0) {
        showToast(clearAll ? "Partition patches reset to Auto" : "Partition patches synced");
        logToTerminal("Partition patches updated (sys=" + (ps || "auto") + ", ven=" + (pv || "auto") + ", boot=" + (pb || "auto") + ")", "ok");
        return refreshAll();
      }
      showToast("Failed to sync partition patches", "err");
      logToTerminal((r.stderr || r.stdout || "Patch sync failed").trim(), "err");
    });
  }
  if (dom.btnSavePartitionPatches) dom.btnSavePartitionPatches.addEventListener("click", function () { runAction(dom.btnSavePartitionPatches, "Syncing...", function () { return savePartitionPatches(false); }); });
  if (dom.btnClearPartitionPatches) dom.btnClearPartitionPatches.addEventListener("click", function () { runAction(dom.btnClearPartitionPatches, "Clearing...", function () { return savePartitionPatches(true); }); });

  // Targets Sheet (3rd-party + optional System Apps + Per-App Keybox)
  function formatAppName(pkg) {
    if (KNOWN_APP_NAMES[pkg]) return KNOWN_APP_NAMES[pkg];
    var parts = pkg.split(".");
    var cand = parts[parts.length - 1] || pkg;
    if (cand.length <= 2 && parts.length > 2) cand = parts[parts.length - 2];
    cand = cand.replace(/[_-]+/g, " ");
    return cand.charAt(0).toUpperCase() + cand.slice(1);
  }

  function matchesCategory(pkg, filter) {
    var lower = pkg.toLowerCase();
    if (filter === "active") return state.targetPkgs.indexOf(pkg) !== -1;
    if (filter === "fintech") return FINTECH_KEYWORDS.some(function (kw) { return lower.indexOf(kw) !== -1; });
    if (filter === "detectors") return DETECTOR_KEYWORDS.some(function (kw) { return lower.indexOf(kw) !== -1; });
    return true;
  }

  function updateTargetCount() {
    var txt = state.targetPkgs.length + " Active";
    if (dom.tileTagApps) dom.tileTagApps.textContent = txt;
    if (dom.targetCountBadge) dom.targetCountBadge.textContent = txt;
  }

  function loadTargetApps(force) {
    if (!dom.appListContainer) return;
    if (state.targetsLoaded && !force) return;
    if (!state.installedPkgs.length) showTargetSkeleton(4);
    var cmd = 'cat ' + CFG + '/target.txt 2>/dev/null; echo; echo "===KBLIST==="; sh ' + MOD + '/target_ctl.sh kb-list 2>/dev/null; echo; echo "===SPLIT==="; pm list packages -3 2>/dev/null | sed "s/^package://" | sort -u';
    ksuExecDeferred(cmd, 25000).then(function (r) {
      if (r.errno !== 0) {
        showToast("Failed to load target list", "err");
        return;
      }
      var kbSplit = (r.stdout || "").split("===KBLIST===");
      var targetRaw = kbSplit[0] || "", rest = kbSplit[1] || "";
      var parts = rest.split("===SPLIT===");
      var kbRaw = parts[0] || "", instRaw = parts[1] || "";

      state.availableKeyboxes = kbRaw.trim().split("\n").map(function (s) { return s.trim(); }).filter(Boolean);
      if (!state.availableKeyboxes.length) state.availableKeyboxes = ["keybox.xml"];

      state.targetModeMap = {};
      state.targetKbMap = {};
      state.targetPkgs = [];
      var curKb = "keybox.xml";
      targetRaw.split("\n").forEach(function (line) {
        line = line.trim();
        if (!line || line.charAt(0) === "#") return;
        if (line.charAt(0) === "[" && line.slice(-1) === "]") {
          curKb = line.slice(1, -1).trim() || "keybox.xml";
          return;
        }
        var mode = "auto";
        if (line.slice(-1) === "!") mode = "gen";
        else if (line.slice(-1) === "?") mode = "hack";
        var pkg = line.replace(/[!?]+$/, "");
        if (!pkg) return;
        state.targetModeMap[pkg] = mode;
        state.targetKbMap[pkg] = curKb;
        if (state.targetPkgs.indexOf(pkg) === -1) state.targetPkgs.push(pkg);
      });

      state.installedPkgs = [];
      instRaw.split("\n").forEach(function (line) {
        var pkg = line.trim();
        if (pkg && state.installedPkgs.indexOf(pkg) === -1) state.installedPkgs.push(pkg);
      });
      if (r.errno === 0) state.targetsLoaded = true;
      updateTargetCount();
      renderTargetApps();
    });
  }

  function loadSystemApps() {
    if (state.systemPkgsLoaded) { renderTargetApps(); return; }
    showTargetSkeleton(5);
    ksuExecDeferred('pm list packages -s 2>/dev/null | sed "s/^package://" | sort -u', 20000).then(function (r) {
      if (r.errno !== 0) {
        showToast("Failed to load system apps", "err");
        renderTargetApps();
        return;
      }
      state.systemPkgs = (r.stdout || "").split("\n").map(function (s) { return s.trim(); }).filter(Boolean);
      if (r.errno === 0) state.systemPkgsLoaded = true;
      renderTargetApps();
    });
  }

  function renderTargetApps() {
    if (!dom.appListContainer) return;
    var search = ((dom.appSearchInput && dom.appSearchInput.value) || "").trim().toLowerCase();
    var list = [];
    if (state.currentFilter === "system") {
      list = state.systemPkgs.slice();
    } else {
      state.targetPkgs.forEach(function (p) { if (list.indexOf(p) === -1) list.push(p); });
      state.installedPkgs.forEach(function (p) { if (list.indexOf(p) === -1) list.push(p); });
      if (state.currentFilter !== "all") {
        list = list.filter(function (p) { return matchesCategory(p, state.currentFilter); });
      }
    }
    if (search) {
      list = list.filter(function (p) {
        return p.toLowerCase().indexOf(search) !== -1 || (KNOWN_APP_NAMES[p] || "").toLowerCase().indexOf(search) !== -1;
      });
    }
    if (!list.length) {
      dom.appListContainer.innerHTML = '<div style="padding:22px;text-align:center;color:var(--nobi-on-surface-variant);font-size:13px;">No matching packages.</div>';
      return;
    }
    if (list.length > 200 && !search) list = list.slice(0, 200);

    var multiKb = state.availableKeyboxes.length > 1;
    var html = "";
    list.forEach(function (pkg) {
      var isCore = (pkg === "com.google.android.gms" || pkg === "com.android.vending" || pkg === "com.google.android.gsf");
      var mode = isCore ? "gen" : (state.targetModeMap[pkg] || "off");
      var label = isCore ? "Locked !" : (mode === "gen" ? "Gen !" : (mode === "hack" ? "Hack ?" : (mode === "auto" ? "Auto" : "Off")));
      var btnCls = isCore ? "mode-btn locked" : (mode === "off" ? "mode-btn" : "mode-btn on");
      var assignedKb = state.targetKbMap[pkg] || "keybox.xml";

      html += '<div class="app-row" data-pkg="' + escapeHtml(pkg) + '">';
      html += '  <div class="app-info">';
      html += '    <div class="app-name">' + escapeHtml(formatAppName(pkg)) + "</div>";
      html += '    <div class="app-pkg">' + escapeHtml(pkg) + "</div>";
      html += "  </div>";
      html += '  <div style="display:flex;align-items:center;gap:6px;flex-shrink:0;">';
      if (multiKb && mode !== "off") {
        html += '<select class="mode-btn" data-kb-pkg="' + escapeHtml(pkg) + '" style="max-width:104px;padding:4px 8px;">';
        state.availableKeyboxes.forEach(function (kb) {
          var sel = (kb === assignedKb) ? " selected" : "";
          var kbLabel = (kb === "keybox.xml") ? "Default" : kb.replace(/\.xml$/i, "");
          html += '<option value="' + escapeHtml(kb) + '"' + sel + ">" + escapeHtml(kbLabel) + "</option>";
        });
        html += "</select>";
      }
      html += '    <button type="button" class="' + btnCls + '" data-cycle-pkg="' + escapeHtml(pkg) + '">' + label + "</button>";
      html += "  </div>";
      html += "</div>";
    });
    dom.appListContainer.innerHTML = html;
  }

  function findAppRow(pkg) {
    if (!dom.appListContainer) return null;
    var rows = dom.appListContainer.children;
    for (var i = 0; i < rows.length; i++) {
      if (rows[i].getAttribute && rows[i].getAttribute("data-pkg") === pkg) return rows[i];
    }
    return null;
  }

  function setTargetMode(pkg, mode) {
    if (pkg === "com.google.android.gms" || pkg === "com.android.vending" || pkg === "com.google.android.gsf") {
      showToast("Core GMS targets stay locked (!)");
      return;
    }
    var prevMode = state.targetModeMap[pkg] || "off";
    if (mode === "off") {
      delete state.targetModeMap[pkg];
      var i = state.targetPkgs.indexOf(pkg);
      if (i !== -1) state.targetPkgs.splice(i, 1);
    } else {
      state.targetModeMap[pkg] = mode;
      if (state.targetPkgs.indexOf(pkg) === -1) state.targetPkgs.push(pkg);
    }
    updateTargetCount();
    var row = findAppRow(pkg);
    var needFullRender = !row || state.currentFilter === "active" || (state.availableKeyboxes.length > 1 && ((prevMode === "off") !== (mode === "off")));
    if (needFullRender) {
      renderTargetApps();
    } else {
      var btn = row.querySelector("[data-cycle-pkg]");
      if (btn) {
        btn.className = mode === "off" ? "mode-btn" : "mode-btn on";
        btn.textContent = mode === "gen" ? "Gen !" : (mode === "hack" ? "Hack ?" : (mode === "auto" ? "Auto" : "Off"));
      }
    }
    ksuExecDeferred("sh " + MOD + "/target_ctl.sh mode " + shq(pkg) + " " + shq(mode), 25000).then(function (r) {
      if (r.errno === 0) {
        logToTerminal("Target " + pkg + " -> " + mode, "ok");
        showToast(formatAppName(pkg) + ": " + mode);
      } else {
        if (prevMode === "off") {
          delete state.targetModeMap[pkg];
          var ri = state.targetPkgs.indexOf(pkg);
          if (ri !== -1) state.targetPkgs.splice(ri, 1);
        } else {
          state.targetModeMap[pkg] = prevMode;
          if (state.targetPkgs.indexOf(pkg) === -1) state.targetPkgs.push(pkg);
        }
        updateTargetCount();
        renderTargetApps();
        showToast("Failed to update target", "err");
      }
    });
  }

  if (dom.appListContainer) {
    dom.appListContainer.addEventListener("click", function (e) {
      var btn = e.target.closest("[data-cycle-pkg]");
      if (!btn) return;
      var pkg = btn.getAttribute("data-cycle-pkg");
      if (pkg === "com.google.android.gms" || pkg === "com.android.vending" || pkg === "com.google.android.gsf") {
        showToast("Core GMS targets are locked (!)");
        return;
      }
      var cur = state.targetModeMap[pkg] || "off";
      var order = ["off", "auto", "gen"];
      setTargetMode(pkg, order[(order.indexOf(cur) + 1) % order.length]);
    });
    dom.appListContainer.addEventListener("change", function (e) {
      var sel = e.target.closest("[data-kb-pkg]");
      if (!sel) return;
      var pkg = sel.getAttribute("data-kb-pkg");
      var kb = sel.value || "keybox.xml";
      var prevKb = state.targetKbMap[pkg] || "keybox.xml";
      state.targetKbMap[pkg] = kb;
      ksuExecDeferred("sh " + MOD + "/target_ctl.sh set-kb " + shq(pkg) + " " + shq(kb), 25000).then(function (r) {
        if (r.errno === 0) {
          logToTerminal("Keybox for " + pkg + " -> " + kb, "ok");
          showToast(formatAppName(pkg) + " -> " + kb);
        } else {
          state.targetKbMap[pkg] = prevKb;
          sel.value = prevKb;
          showToast("Failed to assign keybox", "err");
        }
      });
    });
  }

  dom.filterChips.forEach(function (chip) {
    chip.addEventListener("click", function () {
      dom.filterChips.forEach(function (c) { c.classList.remove("active"); });
      chip.classList.add("active");
      state.currentFilter = chip.getAttribute("data-filter") || "all";
      if (state.currentFilter === "system") loadSystemApps();
      else renderTargetApps();
    });
  });
  var appSearchTimer = null;
  if (dom.appSearchInput) {
    dom.appSearchInput.addEventListener("input", function () {
      clearTimeout(appSearchTimer);
      appSearchTimer = setTimeout(renderTargetApps, 90);
    });
  }

  if (dom.btnResetSafeTargets) {
    dom.btnResetSafeTargets.addEventListener("click", function () {
      runAction(dom.btnResetSafeTargets, "Resetting...", function () {
        showToast("Resetting safe target list...", "spin");
        return ksuExec("sh " + MOD + "/target_ctl.sh reset_default", 25000).then(function (r) {
          if (r.errno === 0) { showToast("Reset to safe defaults"); loadTargetApps(true); }
          else showToast("Reset failed", "err");
        });
      });
    });
  }
  if (dom.btnRebuildTargets) {
    dom.btnRebuildTargets.addEventListener("click", function () {
      runAction(dom.btnRebuildTargets, "Rebuilding...", function () {
        showToast("Rebuilding target list...", "spin");
        return ksuExec("sh " + MOD + "/target_ctl.sh rebuild", 25000).then(function (r) {
          if (r.errno === 0) { showToast("Target list rebuilt"); loadTargetApps(true); }
          else showToast("Rebuild failed", "err");
        });
      });
    });
  }

  function addCustomPackage() {
    if (!dom.customPkgInput) return;
    var pkg = dom.customPkgInput.value.trim();
    if (!/^[a-zA-Z0-9_]+(\.[a-zA-Z0-9_]+)+$/.test(pkg)) {
      showToast("Enter a valid package name", "err");
      return;
    }
    dom.customPkgInput.value = "";
    if (state.targetModeMap[pkg]) { showToast(formatAppName(pkg) + " is already targeted"); return; }
    setTargetMode(pkg, "auto");
  }
  if (dom.btnAddCustomPkg) dom.btnAddCustomPkg.addEventListener("click", addCustomPackage);
  if (dom.customPkgInput) dom.customPkgInput.addEventListener("keydown", function (e) { if (e.key === "Enter") addCustomPackage(); });

  if (dom.btnImportPerAppKb) {
    dom.btnImportPerAppKb.addEventListener("click", function () {
      var rawName = dom.perAppKbNameInput ? dom.perAppKbNameInput.value.trim() : "";
      var xml = dom.perAppKbXmlInput ? dom.perAppKbXmlInput.value.trim() : "";
      if (!rawName || !xml) { showToast("Enter filename and XML content", "warn"); return; }
      if (!/<(?:AndroidAttestation|Keybox)\b/i.test(xml) || xml.indexOf("<PrivateKey") === -1 || xml.indexOf("<Certificate") === -1) {
        showToast("Provide a complete keybox.xml", "err");
        return;
      }
      runAction(dom.btnImportPerAppKb, "Importing...", function () {
        var tmpFile = CFG + "/nobi/tmp/perapp.xml";
        var cmd = "mkdir -p " + CFG + "/nobi/tmp && printf '%s\\n' " + shq(xml) + " > " + tmpFile +
          " && sh " + MOD + "/target_ctl.sh import-kb " + shq(rawName) + " " + tmpFile + "; _rc=$?; rm -f " + tmpFile + "; (exit $_rc)";
        return ksuExec(cmd, 25000).then(function (r) {
          var out = (r.stdout || "").trim();
          if (r.errno === 0 && out.indexOf("ERR:") === -1) {
            if (dom.perAppKbNameInput) dom.perAppKbNameInput.value = "";
            if (dom.perAppKbXmlInput) dom.perAppKbXmlInput.value = "";
            showToast("Added " + out);
            logToTerminal("Added secondary keybox: " + out, "ok");
            loadTargetApps(true);
          } else {
            showToast(out.replace(/^ERR:\s*/, "") || "Import failed", "err");
          }
        });
      });
    });
  }

  // Init
  function init() {
    try { if (window.history && "scrollRestoration" in window.history) window.history.scrollRestoration = "manual"; } catch (e) {}
    applyAppearance(state.theme, state.palette);
    setBootSkeleton(true);
    var stopSkel = function () { setBootSkeleton(false); };
    logToTerminal("Nobi Integrity Fix v1.0.8 initialized.", "ok");

    if (typeof ksu !== "undefined" && ksu.exec) {
      refreshAll().then(stopSkel, stopSkel);
      return;
    }

    var checks = 0;
    var poll = setInterval(function () {
      checks++;
      if (typeof ksu !== "undefined" && ksu.exec) {
        clearInterval(poll);
        refreshAll().then(stopSkel, stopSkel);
      } else if (checks >= 25) {
        clearInterval(poll);
        refreshAll().then(stopSkel, stopSkel);
      }
    }, 40);
  }

  init();
})();
