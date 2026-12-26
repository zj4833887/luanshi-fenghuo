(function () {
  "use strict";

  const STATUS_META = {
    pending: { label: "待处理", color: "#5576de", className: "pending" },
    running: { label: "处理中", color: "#42a5d3", className: "running" },
    success: { label: "绑卡成功", color: "#22a16e", className: "success" },
    failed: { label: "失败", color: "#df4d57", className: "failed" },
    captcha: { label: "待验证", color: "#e58a23", className: "captcha" },
    skipped: { label: "已跳过", color: "#aeb7c8", className: "skipped" },
  };

  const ACCOUNT_STATUS = {
    online: { label: "在线", className: "online" },
    logged_out: { label: "未登录", className: "logged_out" },
    unknown: { label: "未检测", className: "unknown" },
  };

  const SELECTOR_GROUPS = [
    ["logged_in", "已登录页面特征", "每行一个选择器，任意命中即视为已登录"],
    ["card_input", "卡密输入框", "每行一个选择器，按顺序尝试"],
    ["submit", "提交按钮", "每行一个选择器，按顺序尝试"],
    ["success", "成功提示", "每行一个选择器或文字特征"],
    ["failure", "失败提示", "每行一个选择器或文字特征"],
    ["captcha", "验证码/风控提示", "命中后任务会暂停并等待人工处理"],
  ];

  const ROUTES = new Set(["home", "accounts", "orders", "stats", "lookup", "manual"]);
  const DEFAULT_SITES = [
    { key: "jd", name: "京东 E 卡" },
    { key: "ctrip", name: "携程任我行" },
  ];

  const app = {
    state: emptyState(),
    route: routeFromHash(),
    selectedAccountId: null,
    accountSiteFilter: "all",
    manualSite: "jd",
    orderSiteFilter: "all",
    orderStatusFilter: "all",
    orderQuery: "",
    lookupQuery: "",
    offline: false,
    requestInFlight: false,
    pendingConfirm: null,
    configKey: "jd",
  };

  function emptyState() {
    return {
      accounts: [],
      orders: [],
      stats: { pending: 0, running: 0, success: 0, failed: 0, captcha: 0, skipped: 0, total: 0 },
      today: { success: 0, failed: 0 },
      logs: [],
      engine: { running: false, status: "空闲", headless: true },
      sites: DEFAULT_SITES,
      browser: "检测中",
    };
  }

  function $(selector, root) {
    return (root || document).querySelector(selector);
  }

  function $all(selector, root) {
    return Array.from((root || document).querySelectorAll(selector));
  }

  function escapeHtml(value) {
    return String(value == null ? "" : value)
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;")
      .replace(/'/g, "&#039;");
  }

  function escapeAttr(value) {
    return escapeHtml(value).replace(/\n/g, "&#10;").replace(/\r/g, "&#13;");
  }

  function icon(name, extraClass) {
    return '<svg class="icon ' + (extraClass || "") + '" aria-hidden="true"><use href="#i-' + name + '"></use></svg>';
  }

  function routeFromHash() {
    const raw = location.hash.replace(/^#\/?/, "").split("?")[0];
    return ROUTES.has(raw) ? raw : "home";
  }

  function siteName(key) {
    const found = (app.state.sites || []).find(function (site) { return site.key === key; });
    return found ? found.name : (key === "ctrip" ? "携程任我行" : "京东 E 卡");
  }

  function maskCardNumber(value) {
    const text = String(value || "").trim();
    if (!text || text === "—") return "—";
    const compact = text.replace(/\s+/g, "");
    if (compact.length <= 8) return compact;
    return compact.slice(0, 4) + " **** " + compact.slice(-4);
  }

  function maskSecret(value) {
    const text = String(value || "").trim();
    if (!text || text === "—") return "—";
    if (text.includes("*")) return text;
    return text.length <= 4 ? "****" : text.slice(0, 4) + "****";
  }

  function shortTime(value) {
    const text = String(value || "").trim();
    if (!text || text === "—") return "—";
    if (text.length >= 16) return text.slice(5, 16);
    return text;
  }

  function fullTime(value) {
    return String(value || "—");
  }

  function statusBadge(status) {
    const meta = STATUS_META[status] || { label: status || "未知", className: "skipped" };
    return '<span class="badge ' + meta.className + '">' + escapeHtml(meta.label) + "</span>";
  }

  function accountBadge(status) {
    const meta = ACCOUNT_STATUS[status] || ACCOUNT_STATUS.unknown;
    return '<span class="badge ' + meta.className + '">' + escapeHtml(meta.label) + "</span>";
  }

  function emptyStateHtml(iconName, title, description) {
    return '<div class="empty-state">' + icon(iconName) +
      "<strong>" + escapeHtml(title) + "</strong><span>" + escapeHtml(description) + "</span></div>";
  }

  function mergeStats(raw) {
    return Object.assign({ pending: 0, running: 0, success: 0, failed: 0, captcha: 0, skipped: 0, total: 0 }, raw || {});
  }

  function selectedAccounts() {
    const site = app.manualSite;
    return app.state.accounts.filter(function (account) { return account.site === site; });
  }

  function manualSelectedAccount() {
    return app.state.accounts.find(function (account) {
      return account.id === app.selectedAccountId && account.site === app.manualSite;
    }) || null;
  }

  function ensureSelections() {
    if (app.selectedAccountId != null && !app.state.accounts.some(function (item) {
      return item.id === app.selectedAccountId;
    })) {
      app.selectedAccountId = null;
    }
    const candidates = app.route === "manual" ? selectedAccounts() : app.state.accounts;
    if (!candidates.some(function (item) { return item.id === app.selectedAccountId; })) {
      const preferred = candidates.find(function (item) { return item.status === "online"; }) || candidates[0] || null;
      app.selectedAccountId = preferred ? preferred.id : null;
    }
  }

  async function apiPost(path, payload) {
    const response = await fetch(path, {
      method: "POST",
      headers: { "Content-Type": "application/json; charset=utf-8" },
      body: JSON.stringify(payload || {}),
    });
    let data = {};
    try {
      data = await response.json();
    } catch (_error) {
      data = { ok: false, error: "服务器返回了无法识别的数据" };
    }
    if (!response.ok || data.ok === false) {
      throw new Error(data.error || "操作失败（HTTP " + response.status + "）");
    }
    return data;
  }

  async function refreshState() {
    if (app.requestInFlight) return;
    app.requestInFlight = true;
    try {
      const response = await fetch("/api/state", { cache: "no-store" });
      if (!response.ok) throw new Error("状态接口不可用");
      app.state = await response.json();
      app.state.stats = mergeStats(app.state.stats);
      app.state.today = Object.assign({ success: 0, failed: 0 }, app.state.today || {});
      app.offline = false;
      ensureSelections();
      updateShell();
      updatePage();
    } catch (_error) {
      app.offline = true;
      updateShell();
    } finally {
      app.requestInFlight = false;
    }
  }

  function updateShell() {
    const engine = app.state.engine || {};
    const pill = $("#globalEnginePill");
    const pillText = pill ? $("span", pill) : null;
    if (pill && pillText) {
      pill.classList.toggle("running", !app.offline && !!engine.running);
      pill.classList.toggle("offline", app.offline);
      pillText.textContent = app.offline ? "连接中断" : (engine.running ? (engine.status || "运行中") : "空闲");
    }
    const browser = $("#globalBrowser");
    if (browser) browser.textContent = app.state.browser || "检测中";
    const count = $("#sideAccountCount");
    if (count) count.textContent = String(app.state.accounts.length);
  }

  function updateActiveNav() {
    const topRoute = (app.route === "stats" || app.route === "lookup") ? "orders" : app.route;
    $all("[data-nav]").forEach(function (element) {
      const nav = element.getAttribute("data-nav");
      element.classList.toggle("active", nav === app.route || nav === topRoute);
    });
    const group = $("#orderMenuGroup");
    if (group) group.classList.toggle("collapsed", false);
  }

  function renderCurrentPage() {
    app.route = routeFromHash();
    updateActiveNav();
    const root = $("#pageView");
    if (!root) return;
    if (app.route === "accounts") root.innerHTML = accountsTemplate();
    else if (app.route === "orders") root.innerHTML = ordersTemplate();
    else if (app.route === "stats") root.innerHTML = statsTemplate();
    else if (app.route === "lookup") root.innerHTML = lookupTemplate();
    else if (app.route === "manual") root.innerHTML = manualTemplate();
    else root.innerHTML = homeTemplate();
    ensureSelections();
    updatePage();
  }

  function updatePage() {
    if (app.route === "accounts") updateAccountsView();
    else if (app.route === "orders") updateOrdersView();
    else if (app.route === "stats") updateStatsView();
    else if (app.route === "lookup") updateLookupView();
    else if (app.route === "manual") updateManualView();
    else updateHomeView();
  }

  /* ---------- 首页 ---------- */

  function homeTemplate() {
    const metrics = [
      ["accounts", "accountCount", "账号总数", "accounts", "", "已保存到本机"],
      ["check", "todaySuccess", "今日绑卡成功", "green", "", "今日实时统计"],
      ["alert", "todayFailed", "今日失败/待验证", "red", "", "可在订单页重试"],
      ["clock", "pendingCount", "待处理队列", "blue", "", "等待开始绑卡"],
      ["shield", "captchaCount", "等待人工验证", "orange", "", "出现验证码时暂停"],
    ];
    return `
      <section>
        <div class="hero">
          <div class="hero-logo" aria-hidden="true">B</div>
          <div class="hero-copy">
            <span class="hero-kicker">LOCAL AUTOMATION CONSOLE</span>
            <h1>礼品卡自动绑卡助手</h1>
            <p>批量导入卡密、逐张自动绑定、实时查看结果，数据仅保存在这台电脑。</p>
          </div>
          <div class="hero-status">
            <small>任务引擎状态</small>
            <strong id="heroEngineStatus"><i></i><span>空闲</span></strong>
          </div>
        </div>

        <div class="metric-grid">
          ${metrics.map(function (item) {
            return `
              <div class="metric ${item[3] || ""}">
                <div class="metric-icon">${icon(item[0] === "accountCount" ? "accounts" : item[0])}</div>
                <span class="metric-label">${item[2]}</span>
                <strong class="metric-value" id="home_${item[1]}">0</strong>
                <span class="metric-sub">${item[4] || item[5]}</span>
              </div>`;
          }).join("")}
        </div>

        <div class="home-grid">
          <article class="panel">
            <div class="panel-head"><h2>绑卡任务统计</h2><span class="spacer"></span><span class="badge plain">实时</span></div>
            <div class="panel-body">
              <div class="chart-layout">
                <div class="donut-wrap">
                  <div class="donut" id="homeDonut"></div>
                  <div class="donut-center"><strong id="homeDonutTotal">0</strong><span>全部任务</span></div>
                </div>
                <div class="legend" id="homeLegend"></div>
              </div>
            </div>
          </article>

          <article class="panel">
            <div class="panel-head">
              <h2>最近绑卡任务</h2>
              <span class="spacer"></span>
              <a class="btn sm ghost" href="#orders">查看全部</a>
            </div>
            <div class="table-wrap" id="homeRecent"></div>
          </article>
        </div>

        <article class="panel">
          <div class="panel-head"><h2>开始使用</h2><p>按顺序完成四步，即可开始批量绑卡</p></div>
          <div class="panel-body">
            <div class="guide-grid">
              <a class="guide-step" href="#accounts"><span class="guide-num" style="--step:#3157d5">1</span><div><strong>添加并登录账号</strong><span>扫码登录，自动保存登录态</span></div></a>
              <a class="guide-step" href="#manual"><span class="guide-num" style="--step:#5a50d7">2</span><div><strong>选择操作账号</strong><span>按平台选择要绑卡的账号</span></div></a>
              <a class="guide-step" href="#manual"><span class="guide-num" style="--step:#be6e36">3</span><div><strong>导入卡密队列</strong><span>粘贴、文本或表格文件导入</span></div></a>
              <a class="guide-step" href="#manual"><span class="guide-num" style="--step:#259a71">4</span><div><strong>开始并导出结果</strong><span>实时查看状态，支持 Excel/CSV</span></div></a>
            </div>
          </div>
        </article>
      </section>`;
  }

  function updateHomeView() {
    const stats = app.state.stats;
    setText("home_accountCount", app.state.accounts.length);
    setText("home_todaySuccess", app.state.today.success);
    setText("home_todayFailed", app.state.today.failed);
    setText("home_pendingCount", stats.pending);
    setText("home_captchaCount", stats.captcha);

    const hero = $("#heroEngineStatus");
    if (hero) {
      const indicator = $("i", hero);
      const text = $("span", hero);
      if (indicator) indicator.classList.toggle("running", !!(app.state.engine && app.state.engine.running));
      if (text) text.textContent = app.offline ? "连接中断" : ((app.state.engine && app.state.engine.status) || "空闲");
    }

    const recent = app.state.orders.slice(0, 6);
    const target = $("#homeRecent");
    if (target) target.innerHTML = recentTableHtml(recent);
    renderDonut("homeDonut", "homeDonutTotal", "homeLegend", stats);
  }

  function recentTableHtml(orders) {
    if (!orders.length) {
      return emptyStateHtml("orders", "还没有绑卡任务", "前往「手动绑卡」导入卡密后，任务和结果会显示在这里。");
    }
    return `
      <table class="data-table">
        <thead><tr><th>ID</th><th>操作账号</th><th>卡密</th><th>状态</th><th>更新时间</th></tr></thead>
        <tbody>${orders.map(function (order) {
          return `<tr>
            <td class="mono">#${escapeHtml(order.id)}</td>
            <td>${escapeHtml(order.account_name || "—")}</td>
            <td class="mono">${escapeHtml(maskSecret(order.card_pwd))}</td>
            <td>${statusBadge(order.status)}</td>
            <td title="${escapeAttr(fullTime(order.updated_at))}">${escapeHtml(shortTime(order.updated_at))}</td>
          </tr>`;
        }).join("")}</tbody>
      </table>`;
  }

  function donutGradient(stats) {
    const total = Number(stats.total || 0);
    if (!total) return "#e7ebf3";
    const segments = [];
    let offset = 0;
    ["success", "failed", "captcha", "pending", "running", "skipped"].forEach(function (key) {
      const count = Number(stats[key] || 0);
      if (!count) return;
      const start = offset;
      offset += count / total * 100;
      segments.push(STATUS_META[key].color + " " + start.toFixed(2) + "% " + offset.toFixed(2) + "%");
    });
    return "conic-gradient(" + segments.join(",") + ")";
  }

  function renderDonut(donutId, totalId, legendId, rawStats) {
    const stats = mergeStats(rawStats);
    const donut = document.getElementById(donutId);
    const total = document.getElementById(totalId);
    const legend = document.getElementById(legendId);
    if (donut) donut.style.background = donutGradient(stats);
    if (total) total.textContent = String(stats.total || 0);
    if (legend) {
      const keys = ["success", "failed", "captcha", "pending", "running", "skipped"];
      legend.innerHTML = keys.map(function (key) {
        const meta = STATUS_META[key];
        return `<div class="legend-row"><i style="--c:${meta.color}"></i><span>${escapeHtml(meta.label)}</span><b>${Number(stats[key] || 0)}</b></div>`;
      }).join("");
    }
  }

  function setText(id, value) {
    const element = document.getElementById(id);
    if (element) element.textContent = String(value == null ? "" : value);
  }

  /* ---------- 账号管理 ---------- */

  function accountsTemplate() {
    return `
      <section>
        <div class="page-head">
          <div class="page-title">
            <h1>绑卡账号</h1>
            <p>添加各平台账号并扫码登录，登录态仅保存在本机。</p>
          </div>
          <div class="toolbar">
            <button class="btn" type="button" data-action="open-config">${icon("settings")}站点配置</button>
            <button class="btn primary" type="button" data-action="open-account-modal">${icon("plus")}新增账号</button>
          </div>
        </div>

        <div class="summary-strip">
          <div class="mini-stat"><span class="metric-icon">${icon("accounts")}</span><div><strong id="accountsTotal">0</strong><span>全部账号</span></div></div>
          <div class="mini-stat"><span class="metric-icon" style="color:#188f61;background:#e8f8f0">${icon("check")}</span><div><strong id="accountsOnline">0</strong><span>在线账号</span></div></div>
          <div class="mini-stat"><span class="metric-icon" style="color:#dc7b1a;background:#fff5e7">${icon("alert")}</span><div><strong id="accountsOffline">0</strong><span>未登录 / 未检测</span></div></div>
        </div>

        <article class="panel">
          <div class="accounts-toolbar toolbar">
            <div class="segmented" id="accountSiteFilter">
              <button type="button" data-action="account-filter" data-site="all" class="active">全部平台</button>
              <button type="button" data-action="account-filter" data-site="jd">京东 E 卡</button>
              <button type="button" data-action="account-filter" data-site="ctrip">携程任我行</button>
            </div>
            <span class="spacer"></span>
            <div class="input-wrap" style="width:220px">
              ${icon("search")}
              <input class="input" id="accountSearch" type="search" placeholder="搜索账号名">
            </div>
          </div>
          <div class="table-wrap" id="accountsTable"></div>
        </article>
      </section>`;
  }

  function filteredAccounts() {
    const query = String((document.getElementById("accountSearch") || {}).value || "").trim().toLowerCase();
    return app.state.accounts.filter(function (account) {
      if (app.accountSiteFilter !== "all" && account.site !== app.accountSiteFilter) return false;
      if (query && !String(account.name || "").toLowerCase().includes(query)) return false;
      return true;
    });
  }

  function updateAccountsView() {
    const accounts = app.state.accounts;
    setText("accountsTotal", accounts.length);
    setText("accountsOnline", accounts.filter(function (item) { return item.status === "online"; }).length);
    setText("accountsOffline", accounts.filter(function (item) { return item.status !== "online"; }).length);
    $all("[data-action='account-filter']").forEach(function (button) {
      button.classList.toggle("active", button.getAttribute("data-site") === app.accountSiteFilter);
    });
    const target = $("#accountsTable");
    if (!target) return;
    const rows = filteredAccounts();
    if (!rows.length) {
      target.innerHTML = emptyStateHtml("accounts", "没有找到账号", "点击右上角「新增账号」，或切换平台筛选条件。");
      return;
    }
    target.innerHTML = `
      <table class="data-table">
        <thead>
          <tr>
            <th style="width:42px"></th><th>ID</th><th>账号名</th><th>所属平台</th><th>登录状态</th>
            <th>已保存 Cookie</th><th>最后检查</th><th>操作</th>
          </tr>
        </thead>
        <tbody>${rows.map(function (account) {
          const selected = account.id === app.selectedAccountId;
          return `<tr class="clickable ${selected ? "selected" : ""}" data-account-row="${account.id}">
            <td><input class="row-radio" type="radio" name="accountChoice" ${selected ? "checked" : ""} aria-label="选择账号"></td>
            <td class="mono">${escapeHtml(account.id)}</td>
            <td><div class="account-name"><span class="avatar-sm">${escapeHtml(String(account.name || "?").slice(0, 1).toUpperCase())}</span>${escapeHtml(account.name)}</div></td>
            <td><span class="badge plain">${escapeHtml(account.site_name || siteName(account.site))}</span></td>
            <td>${accountBadge(account.status)}</td>
            <td>${Number(account.cookie_count || 0)} 个</td>
            <td title="${escapeAttr(fullTime(account.last_checked))}">${escapeHtml(shortTime(account.last_checked))}</td>
            <td>
              <div class="actions">
                <button class="btn sm soft" type="button" data-action="login-account" data-id="${account.id}">${icon("login")}登录</button>
                <button class="btn sm" type="button" data-action="refresh-account" data-id="${account.id}">${icon("refresh")}检测</button>
                <button class="btn sm danger icon-btn" type="button" data-action="delete-account" data-id="${account.id}" title="删除账号">${icon("trash")}</button>
              </div>
            </td>
          </tr>`;
        }).join("")}</tbody>
      </table>`;
  }

  /* ---------- 订单列表 ---------- */

  function ordersTemplate() {
    return `
      <section>
        <div class="page-head">
          <div class="page-title">
            <h1>订单列表</h1>
            <p>查看每张卡密的绑卡状态，失败和待验证任务可以重新加入队列。</p>
          </div>
          <div class="toolbar">
            <button class="btn" type="button" data-action="export-csv">${icon("download")}导出 CSV</button>
            <button class="btn primary" type="button" data-action="export-xlsx">${icon("download")}导出 Excel</button>
          </div>
        </div>

        <article class="panel filter-card">
          <div class="filter-row">
            <div class="filter-item">
              <label for="orderSiteFilter">所属平台</label>
              <select class="select" id="orderSiteFilter">
                <option value="all">全部平台</option>
                <option value="jd">京东 E 卡</option>
                <option value="ctrip">携程任我行</option>
              </select>
            </div>
            <div class="filter-item">
              <label for="orderStatusFilter">任务状态</label>
              <select class="select" id="orderStatusFilter">
                <option value="all">全部状态</option>
                <option value="pending">待处理</option>
                <option value="running">处理中</option>
                <option value="success">绑卡成功</option>
                <option value="failed">失败</option>
                <option value="captcha">待验证</option>
                <option value="skipped">已跳过</option>
              </select>
            </div>
            <div class="filter-item wide">
              <label for="orderQuery">搜索</label>
              <div class="input-wrap">${icon("search")}<input class="input" id="orderQuery" type="search" placeholder="账号、卡号或说明"></div>
            </div>
            <button class="btn" type="button" data-action="clear-order-filters">重置筛选</button>
          </div>
        </article>

        <div class="status-strip" id="orderSummary"></div>

        <article class="panel">
          <div class="panel-head">
            <h2>绑卡记录</h2>
            <span id="orderVisibleCount" class="badge plain">0 条</span>
            <span class="spacer"></span>
            <button class="btn sm" type="button" data-action="retry-orders">${icon("refresh")}重试失败/待验证</button>
            <button class="btn sm danger" type="button" data-action="clear-orders">${icon("trash")}清空结果</button>
          </div>
          <div class="table-wrap" id="ordersTable"></div>
        </article>
      </section>`;
  }

  function filteredOrders() {
    const query = app.orderQuery.trim().toLowerCase();
    return app.state.orders.filter(function (order) {
      if (app.orderSiteFilter !== "all" && order.site !== app.orderSiteFilter) return false;
      if (app.orderStatusFilter !== "all" && order.status !== app.orderStatusFilter) return false;
      if (!query) return true;
      const haystack = [
        order.account_name, order.card_no, order.card_pwd, order.message, order.batch_id, String(order.id),
      ].join(" ").toLowerCase();
      return haystack.includes(query);
    });
  }

  function orderTableHtml(orders, compact) {
    if (!orders.length) {
      return emptyStateHtml("orders", "没有符合条件的记录", "调整筛选条件，或在「手动绑卡」中导入新的卡密。");
    }
    if (compact) {
      return `
        <table class="data-table">
          <thead><tr><th>ID</th><th>卡号</th><th>卡密</th><th>状态</th><th>说明</th><th>更新时间</th></tr></thead>
          <tbody>${orders.map(function (order) {
            return `<tr title="${escapeAttr(order.message || "")}">
              <td class="mono">#${escapeHtml(order.id)}</td>
              <td class="mono">${escapeHtml(maskCardNumber(order.card_no))}</td>
              <td class="mono">${escapeHtml(maskSecret(order.card_pwd))}</td>
              <td>${statusBadge(order.status)}</td>
              <td class="message-cell">${escapeHtml(order.message || "—")}</td>
              <td title="${escapeAttr(fullTime(order.updated_at))}">${escapeHtml(shortTime(order.updated_at))}</td>
            </tr>`;
          }).join("")}</tbody>
        </table>`;
    }
    return `
      <table class="data-table">
        <thead>
          <tr>
            <th>ID</th><th>批次</th><th>操作账号</th><th>平台</th><th>卡号</th><th>卡密</th>
            <th>结果</th><th>说明</th><th>尝试</th><th>更新时间</th>
          </tr>
        </thead>
        <tbody>${orders.map(function (order) {
          return `<tr>
            <td class="mono">#${escapeHtml(order.id)}</td>
            <td class="mono">${escapeHtml(order.batch_id || "—")}</td>
            <td>${escapeHtml(order.account_name || "—")}</td>
            <td>${escapeHtml(order.site_name || siteName(order.site))}</td>
            <td class="mono">${escapeHtml(maskCardNumber(order.card_no))}</td>
            <td class="mono">${escapeHtml(maskSecret(order.card_pwd))}</td>
            <td>${statusBadge(order.status)}</td>
            <td class="message-cell" title="${escapeAttr(order.message || "")}">${escapeHtml(order.message || "—")}</td>
            <td>${Number(order.attempts || 0)}</td>
            <td title="${escapeAttr(fullTime(order.updated_at))}">${escapeHtml(shortTime(order.updated_at))}</td>
          </tr>`;
        }).join("")}</tbody>
      </table>`;
  }

  function updateOrdersView() {
    const siteSelect = $("#orderSiteFilter");
    const statusSelect = $("#orderStatusFilter");
    if (siteSelect) siteSelect.value = app.orderSiteFilter;
    if (statusSelect) statusSelect.value = app.orderStatusFilter;
    const stats = app.state.stats;
    const summary = $("#orderSummary");
    if (summary) {
      summary.innerHTML = [
        ["", "全部", stats.total],
        ["success", "成功", stats.success],
        ["failed", "失败", stats.failed],
        ["captcha", "待验证", stats.captcha],
        ["pending", "待处理", stats.pending],
        ["running", "处理中", stats.running],
      ].map(function (item) {
        return `<span class="status-chip ${item[0]}">${item[1]} <b>${Number(item[2] || 0)}</b></span>`;
      }).join("");
    }
    const rows = filteredOrders();
    setText("orderVisibleCount", rows.length + " 条");
    const table = $("#ordersTable");
    if (table) table.innerHTML = orderTableHtml(rows, false);
  }

  /* ---------- 统计分析 ---------- */

  function statsTemplate() {
    return `
      <section>
        <div class="page-head">
          <div class="page-title">
            <h1>绑卡统计</h1>
            <p>汇总所有平台的任务处理结果、平台分布和最近运行日志。</p>
          </div>
          <div class="toolbar">
            <a class="btn" href="#orders">${icon("orders")}返回订单列表</a>
            <button class="btn primary" type="button" data-action="export-xlsx">${icon("download")}导出 Excel</button>
          </div>
        </div>

        <div class="metric-grid">
          <div class="metric"><div class="metric-icon">${icon("orders")}</div><span class="metric-label">任务总数</span><strong class="metric-value" id="statsTotal">0</strong><span class="metric-sub">全部导入记录</span></div>
          <div class="metric green"><div class="metric-icon">${icon("check")}</div><span class="metric-label">绑卡成功</span><strong class="metric-value" id="statsSuccess">0</strong><span class="metric-sub">已完成</span></div>
          <div class="metric red"><div class="metric-icon">${icon("alert")}</div><span class="metric-label">绑定失败</span><strong class="metric-value" id="statsFailed">0</strong><span class="metric-sub">可重新加入队列</span></div>
          <div class="metric orange"><div class="metric-icon">${icon("shield")}</div><span class="metric-label">待人工验证</span><strong class="metric-value" id="statsCaptcha">0</strong><span class="metric-sub">风控验证后重试</span></div>
          <div class="metric cyan"><div class="metric-icon">${icon("clock")}</div><span class="metric-label">待处理 / 处理中</span><strong class="metric-value" id="statsWaiting">0</strong><span class="metric-sub">当前队列</span></div>
        </div>

        <div class="stats-layout">
          <article class="panel">
            <div class="panel-head"><h2>任务状态分布</h2><span class="spacer"></span><span class="badge plain">全部平台</span></div>
            <div class="stats-chart-body">
              <div class="donut-wrap">
                <div class="donut" id="statsDonut"></div>
                <div class="donut-center"><strong id="statsDonutTotal">0</strong><span>全部任务</span></div>
              </div>
              <div class="legend" id="statsLegend"></div>
            </div>
          </article>
          <article class="panel">
            <div class="panel-head"><h2>平台任务分布</h2><p>按导入平台统计</p></div>
            <div class="panel-body"><div class="site-bars" id="siteBars"></div></div>
          </article>
        </div>

        <article class="panel">
          <div class="panel-head"><h2>最近运行日志</h2><span class="spacer"></span><span class="badge plain" id="logCount">0 条</span></div>
          <div class="log-view large-log" id="statsLogs"></div>
        </article>
      </section>`;
  }

  function updateStatsView() {
    const stats = app.state.stats;
    setText("statsTotal", stats.total);
    setText("statsSuccess", stats.success);
    setText("statsFailed", stats.failed);
    setText("statsCaptcha", stats.captcha);
    setText("statsWaiting", Number(stats.pending || 0) + Number(stats.running || 0));
    renderDonut("statsDonut", "statsDonutTotal", "statsLegend", stats);
    const bars = $("#siteBars");
    if (bars) {
      const sites = app.state.sites || DEFAULT_SITES;
      const max = Math.max(1, ...sites.map(function (site) {
        return app.state.orders.filter(function (order) { return order.site === site.key; }).length;
      }));
      bars.innerHTML = sites.map(function (site) {
        const orders = app.state.orders.filter(function (order) { return order.site === site.key; });
        const success = orders.filter(function (order) { return order.status === "success"; }).length;
        const width = orders.length ? Math.max(5, Math.round(orders.length / max * 100)) : 0;
        return `<div>
          <div class="site-bar-head"><span>${escapeHtml(site.name)}</span><span>成功 <b>${success}</b> / 共 <b>${orders.length}</b></span></div>
          <div class="bar-track"><div class="bar-fill" style="width:${width}%"></div></div>
        </div>`;
      }).join("");
    }
    renderLogs($("#statsLogs"), app.state.logs);
    setText("logCount", app.state.logs.length + " 条");
  }

  /* ---------- 查卡 ---------- */

  function lookupTemplate() {
    return `
      <section>
        <div class="page-head">
          <div class="page-title">
            <h1>查卡列表</h1>
            <p>在本机已导入的绑卡记录中，按卡号、卡密前缀、账号或批次查询。</p>
          </div>
        </div>
        <div class="notice info" style="margin-bottom:14px">
          ${icon("help")}
          <span>这里查询的是本机绑卡队列记录，不会向发卡平台发起余额查询，也不会消耗卡密。</span>
        </div>
        <article class="panel lookup-card">
          <div class="lookup-search">
            <div class="input-wrap">${icon("search")}<input class="input" id="lookupInput" type="search" placeholder="输入卡号、卡密前缀、账号或批次号" value="${escapeAttr(app.lookupQuery)}"></div>
            <button class="btn primary" type="button" data-action="lookup-search">${icon("search")}查询</button>
          </div>
        </article>
        <article class="panel">
          <div class="panel-head"><h2>查询结果</h2><span class="spacer"></span><span class="badge plain" id="lookupCount">0 条</span></div>
          <div class="table-wrap" id="lookupTable"></div>
        </article>
      </section>`;
  }

  function updateLookupView() {
    const query = app.lookupQuery.trim().toLowerCase();
    let rows = app.state.orders;
    if (query) {
      rows = rows.filter(function (order) {
        return [order.card_no, order.card_pwd, order.account_name, order.batch_id, String(order.id)]
          .join(" ").toLowerCase().includes(query);
      });
    } else {
      rows = [];
    }
    setText("lookupCount", rows.length + " 条");
    const table = $("#lookupTable");
    if (!table) return;
    if (!query) {
      table.innerHTML = emptyStateHtml("search", "输入关键词开始查询", "可输入卡号、卡密前缀、操作账号或导入批次号。");
    } else {
      table.innerHTML = orderTableHtml(rows, false);
    }
  }

  /* ---------- 手动绑卡 ---------- */

  function manualTemplate() {
    return `
      <section>
        <div class="page-head" style="margin-bottom:8px">
          <div class="page-title">
            <h1>手动绑卡</h1>
            <p>选择账号、导入卡密并管理绑卡队列。</p>
          </div>
          <div class="toolbar">
            <button class="btn" type="button" data-action="open-config">${icon("settings")}站点配置</button>
          </div>
        </div>

        <div class="site-tabs" id="manualSiteTabs"></div>

        <div class="manual-top">
          <article class="panel manual-accounts">
            <div class="panel-head"><h2>操作账号</h2><span class="spacer"></span><span class="badge plain" id="manualAccountCount">0 个</span></div>
            <div class="table-wrap" id="manualAccountsTable"></div>
            <div class="manual-account-tools">
              <button class="btn sm" type="button" data-action="open-account-modal">${icon("plus")}新增</button>
              <button class="btn sm soft" type="button" data-action="login-selected">${icon("login")}登录</button>
              <button class="btn sm" type="button" data-action="refresh-selected">${icon("refresh")}检测</button>
              <button class="btn sm danger icon-btn" type="button" data-action="delete-selected" title="删除选中账号">${icon("trash")}</button>
            </div>
            <div class="selected-account" id="manualSelectedAccount"></div>
          </article>

          <article class="panel manual-queue">
            <div class="manual-queue-head">
              <div class="toolbar">
                <h2 style="margin:0;font-size:15px">绑卡队列与结果</h2>
                <span class="badge plain" id="manualEngineStatus">空闲</span>
                <span class="spacer"></span>
                <div class="queue-summary" id="manualQueueSummary"></div>
              </div>
              <div class="toolbar">
                <button class="btn primary" type="button" id="bindStartBtn" data-action="bind-start">${icon("play")}开始绑卡</button>
                <button class="btn danger" type="button" id="bindStopBtn" data-action="bind-stop">${icon("stop")}停止</button>
                <button class="btn" type="button" id="bindRetryBtn" data-action="retry-orders">${icon("refresh")}重试失败/待验证</button>
                <span class="spacer"></span>
                <button class="btn sm" type="button" data-action="export-csv">${icon("download")}CSV</button>
                <button class="btn sm" type="button" data-action="export-xlsx">${icon("download")}Excel</button>
                <button class="btn sm danger" type="button" id="bindClearBtn" data-action="clear-orders">${icon("trash")}清空</button>
              </div>
            </div>
            <div class="table-wrap" id="manualOrdersTable"></div>
          </article>
        </div>

        <div class="manual-bottom">
          <article class="panel import-panel">
            <div class="panel-head"><h2>导入卡密</h2><span class="spacer"></span><span class="badge plain">每行一张</span></div>
            <div class="panel-body">
              <textarea class="textarea" id="manualCardText" placeholder="每行输入一张：&#10;卡号,卡密&#10;或仅输入卡密"></textarea>
              <div class="import-actions">
                <button class="btn sm" type="button" data-action="pick-file">${icon("upload")}导入文件</button>
                <input type="file" id="cardFileInput" accept=".txt,.csv,.tsv,.xlsx,.xls" hidden>
                <button class="btn sm soft" type="button" data-action="queue-text">加入队列</button>
                <button class="btn sm primary" type="button" data-action="bind-start">${icon("play")}导入并开始</button>
              </div>
              <div class="field-help">支持 TXT、CSV、TSV、Excel。仅输入卡密时卡号会留空，由页面自动识别；也可按“卡号,卡密”成对导入。</div>
            </div>
          </article>

          <article class="panel log-panel">
            <div class="panel-head"><h2>运行日志</h2><span class="spacer"></span><span class="badge plain" id="manualLogCount">0 条</span></div>
            <div class="log-view" id="manualLogs"></div>
          </article>
        </div>
      </section>`;
  }

  function updateManualView() {
    if (!$("#manualSiteTabs")) return;
    ensureSelections();
    const sites = app.state.sites || DEFAULT_SITES;
    $("#manualSiteTabs").innerHTML = sites.map(function (site) {
      return `<button type="button" class="site-tab ${site.key === app.manualSite ? "active" : ""}" data-action="manual-site" data-site="${escapeAttr(site.key)}">${escapeHtml(site.name)}</button>`;
    }).join("");

    const accounts = selectedAccounts();
    setText("manualAccountCount", accounts.length + " 个");
    const accountTable = $("#manualAccountsTable");
    if (accountTable) {
      accountTable.innerHTML = accounts.length ? `
        <table class="data-table compact-table">
          <thead><tr><th style="width:32px"></th><th>账号</th><th>状态</th></tr></thead>
          <tbody>${accounts.map(function (account) {
            const selected = account.id === app.selectedAccountId;
            return `<tr class="clickable ${selected ? "selected" : ""}" data-account-row="${account.id}">
              <td><input class="row-radio" type="radio" name="manualAccountChoice" ${selected ? "checked" : ""} aria-label="选择账号"></td>
              <td title="${escapeAttr(account.name)}"><strong>${escapeHtml(account.name)}</strong></td>
              <td>${accountBadge(account.status)}</td>
            </tr>`;
          }).join("")}</tbody>
        </table>` : emptyStateHtml("accounts", "当前平台还没有账号", "点击上方「新增」添加账号，再完成登录。");
    }

    const selected = manualSelectedAccount();
    const selectedBox = $("#manualSelectedAccount");
    if (selectedBox) {
      selectedBox.innerHTML = selected ? `
        <h4>${escapeHtml(selected.name)} ${accountBadge(selected.status)}</h4>
        <div class="selected-account-grid">
          <div><small>所属平台</small><strong>${escapeHtml(selected.site_name || siteName(selected.site))}</strong></div>
          <div><small>账号 ID</small><strong>#${escapeHtml(selected.id)}</strong></div>
          <div><small>已保存 Cookie</small><strong>${Number(selected.cookie_count || 0)} 个</strong></div>
          <div><small>最后检查</small><strong>${escapeHtml(shortTime(selected.last_checked))}</strong></div>
        </div>` : '<div class="field-help">请在账号列表中选择一个操作账号。</div>';
    }

    const engine = app.state.engine || {};
    const running = !!engine.running;
    setText("manualEngineStatus", app.offline ? "连接中断" : (engine.status || "空闲"));
    const engineBadge = $("#manualEngineStatus");
    if (engineBadge) engineBadge.className = "badge " + (running ? "running" : "skipped");
    const disabledStart = running || !selected;
    setButtonDisabled("bindStartBtn", disabledStart);
    setButtonDisabled("bindStopBtn", !running);
    $all("[data-action='bind-start']").forEach(function (button) { button.disabled = running || !selected; });
    setButtonDisabled("bindClearBtn", running);

    const stats = app.state.stats;
    const summary = $("#manualQueueSummary");
    if (summary) {
      summary.innerHTML = [
        ["", "共 <b>" + Number(stats.total || 0) + "</b>"],
        ["success", "成功 <b>" + Number(stats.success || 0) + "</b>"],
        ["failed", "失败 <b>" + Number(stats.failed || 0) + "</b>"],
        ["captcha", "待验证 <b>" + Number(stats.captcha || 0) + "</b>"],
        ["pending", "待处理 <b>" + Number(stats.pending || 0) + "</b>"],
      ].map(function (item) {
        return '<span class="small-pill ' + item[0] + '">' + item[1] + "</span>";
      }).join("");
    }
    const queueTable = $("#manualOrdersTable");
    if (queueTable) {
      let visible = app.state.orders.filter(function (order) { return order.site === app.manualSite; });
      if (selected) {
        visible = visible.filter(function (order) { return order.account_id === selected.id; });
      }
      queueTable.innerHTML = orderTableHtml(visible.slice(0, 200), true);
    }
    renderLogs($("#manualLogs"), app.state.logs.slice(-80));
    setText("manualLogCount", app.state.logs.length + " 条");
  }

  function setButtonDisabled(id, disabled) {
    const button = document.getElementById(id);
    if (button) button.disabled = !!disabled;
  }

  /* ---------- 日志 ---------- */

  function renderLogs(container, logs) {
    if (!container) return;
    const pinned = container.scrollHeight - container.scrollTop - container.clientHeight < 46;
    if (!logs || !logs.length) {
      container.innerHTML = '<div style="color:#9aa8c0">暂无运行日志</div>';
      return;
    }
    container.innerHTML = logs.map(function (entry) {
      const level = String(entry.level || "INFO").toUpperCase();
      return `<div class="log-line">
        <span class="log-time">${escapeHtml(entry.created_at || "")}</span>
        <span class="log-level ${escapeAttr(level)}">${escapeHtml(level)}</span>
        <span class="log-msg">${escapeHtml(entry.message || "")}</span>
      </div>`;
    }).join("");
    if (pinned) container.scrollTop = container.scrollHeight;
  }

  /* ---------- 交互操作 ---------- */

  async function runAction(label, work) {
    try {
      await work();
    } catch (error) {
      toast(error && error.message ? error.message : label + "失败", "error");
    }
  }

  async function startBinding() {
    const account = manualSelectedAccount();
    if (!account) throw new Error("请先选择操作账号");
    const textarea = $("#manualCardText");
    const text = textarea ? textarea.value.trim() : "";
    if (text) {
      const queued = await apiPost("/api/cards/text", {
        account_id: account.id,
        site: app.manualSite,
        text: text,
      });
      if (textarea) textarea.value = "";
      toast("已导入 " + queued.count + " 张卡密", "success");
    }
    await apiPost("/api/bind/start", {});
    toast("绑卡任务已启动", "success");
    await refreshState();
  }

  async function queueManualText() {
    const account = manualSelectedAccount();
    if (!account) throw new Error("请先选择操作账号");
    const textarea = $("#manualCardText");
    const text = textarea ? textarea.value.trim() : "";
    if (!text) throw new Error("请先粘贴卡密，每行一张");
    const result = await apiPost("/api/cards/text", {
      account_id: account.id,
      site: app.manualSite,
      text: text,
    });
    if (textarea) textarea.value = "";
    toast("已加入队列：" + result.count + " 张卡密", "success");
    await refreshState();
  }

  async function importCardFile(file) {
    if (!file) return;
    const account = manualSelectedAccount();
    if (!account) throw new Error("请先选择操作账号");
    if (file.size > 8 * 1024 * 1024) throw new Error("文件超过 8 MB，请拆分后导入");
    const buffer = await file.arrayBuffer();
    const bytes = new Uint8Array(buffer);
    let binary = "";
    const chunk = 0x8000;
    for (let index = 0; index < bytes.length; index += chunk) {
      binary += String.fromCharCode.apply(null, bytes.subarray(index, index + chunk));
    }
    const encoded = btoa(binary);
    const result = await apiPost("/api/cards/file", {
      account_id: account.id,
      site: app.manualSite,
      filename: file.name,
      content_base64: encoded,
    });
    toast("已从文件导入 " + result.count + " 张卡密", "success");
    await refreshState();
  }

  function confirmDialog(title, message, confirmLabel, tone, callback) {
    app.pendingConfirm = callback;
    openModal(`
      <div class="modal">
        <div class="modal-head">
          <h2>${escapeHtml(title)}</h2>
          <button class="modal-close" type="button" data-action="close-modal" aria-label="关闭">${icon("close")}</button>
        </div>
        <div class="modal-body"><div class="detail-list"><div>${escapeHtml(message)}</div></div></div>
        <div class="modal-foot">
          <button class="btn" type="button" data-action="close-modal">取消</button>
          <button class="btn ${tone === "danger" ? "danger" : "primary"}" type="button" data-action="confirm-ok">${escapeHtml(confirmLabel)}</button>
        </div>
      </div>`);
  }

  function openModal(html) {
    const root = $("#modalRoot");
    if (root) root.innerHTML = '<div class="modal-backdrop" data-modal-backdrop>' + html + "</div>";
  }

  function closeModal() {
    app.pendingConfirm = null;
    const root = $("#modalRoot");
    if (root) root.innerHTML = "";
  }

  function openAccountModal() {
    openModal(`
      <div class="modal">
        <div class="modal-head">
          <h2>新增绑卡账号</h2>
          <button class="modal-close" type="button" data-action="close-modal" aria-label="关闭">${icon("close")}</button>
        </div>
        <form id="accountForm">
          <div class="modal-body">
            <div class="field">
              <label for="newAccountName">账号名称</label>
              <input class="input" id="newAccountName" name="name" maxlength="80" autocomplete="off" placeholder="例如：京东账号 A" required>
              <span class="field-help">用于区分不同账号，不会发送到平台。</span>
            </div>
            <div class="field">
              <label for="newAccountSite">所属平台</label>
              <select class="select" id="newAccountSite" name="site">
                ${(app.state.sites || DEFAULT_SITES).map(function (site) {
                  return `<option value="${escapeAttr(site.key)}" ${site.key === app.manualSite ? "selected" : ""}>${escapeHtml(site.name)}</option>`;
                }).join("")}
              </select>
            </div>
          </div>
          <div class="modal-foot">
            <button class="btn" type="button" data-action="close-modal">取消</button>
            <button class="btn primary" type="submit">${icon("plus")}创建账号</button>
          </div>
        </form>
      </div>`);
    setTimeout(function () {
      const input = $("#newAccountName");
      if (input) input.focus();
    }, 0);
  }

  async function openSiteConfigModal(key) {
    const siteKey = key || app.manualSite || "jd";
    app.configKey = siteKey;
    const response = await fetch("/api/site-config?key=" + encodeURIComponent(siteKey), { cache: "no-store" });
    const data = await response.json();
    if (!response.ok || data.ok === false) throw new Error(data.error || "读取站点配置失败");
    renderSiteConfigModal(data.config);
  }

  function renderSiteConfigModal(config) {
    const sites = app.state.sites || DEFAULT_SITES;
    const selectors = config.selectors || {};
    openModal(`
      <div class="modal wide">
        <div class="modal-head">
          <h2>站点配置</h2>
          <button class="modal-close" type="button" data-action="close-modal" aria-label="关闭">${icon("close")}</button>
        </div>
        <form id="siteConfigForm">
          <div class="modal-body">
            <div class="notice info">${icon("help")}<span>选择器按行填写，程序会从上到下尝试。修改后保存在本机 data/site_config.json。</span></div>
            <div class="field">
              <label for="configSite">平台</label>
              <select class="select" id="configSite" name="key">
                ${sites.map(function (site) {
                  return `<option value="${escapeAttr(site.key)}" ${site.key === config.key ? "selected" : ""}>${escapeHtml(site.name)}</option>`;
                }).join("")}
              </select>
            </div>
            <div class="form-grid-2">
              <div class="field">
                <label for="configLoginUrl">登录页面 URL</label>
                <input class="input" id="configLoginUrl" name="login_url" value="${escapeAttr(config.login_url || "")}" placeholder="https://...">
              </div>
              <div class="field">
                <label for="configBindUrl">绑卡页面 URL</label>
                <input class="input" id="configBindUrl" name="bind_url" value="${escapeAttr(config.bind_url || "")}" placeholder="https://...">
              </div>
            </div>
            <div class="field">
              <label for="configCookieNames">登录态 Cookie 名称</label>
              <input class="input" id="configCookieNames" name="login_cookie_names" value="${escapeAttr((config.login_cookie_names || []).join(", "))}" placeholder="多个名称用英文逗号分隔">
              <span class="field-help">只填写 Cookie 名称，不要填写 Cookie 值。</span>
            </div>
            <div class="selector-grid">
              ${SELECTOR_GROUPS.map(function (group) {
                const values = Array.isArray(selectors[group[0]]) ? selectors[group[0]].join("\n") : "";
                return `<div class="field">
                  <label>${escapeHtml(group[1])}</label>
                  <textarea class="textarea" data-selector-group="${escapeAttr(group[0])}">${escapeHtml(values)}</textarea>
                  <span class="field-help">${escapeHtml(group[2])}</span>
                </div>`;
              }).join("")}
            </div>
          </div>
          <div class="modal-foot">
            <button class="btn" type="button" data-action="close-modal">取消</button>
            <button class="btn primary" type="submit">${icon("check")}保存配置</button>
          </div>
        </form>
      </div>`);
  }

  async function saveAccountForm() {
    const nameInput = $("#newAccountName");
    const siteInput = $("#newAccountSite");
    const result = await apiPost("/api/accounts", {
      name: nameInput ? nameInput.value.trim() : "",
      site: siteInput ? siteInput.value : "jd",
    });
    closeModal();
    app.selectedAccountId = result.id;
    app.manualSite = siteInput ? siteInput.value : app.manualSite;
    toast("账号已创建", "success");
    await refreshState();
  }

  async function saveSiteConfigForm() {
    const selectors = {};
    $all("[data-selector-group]").forEach(function (textarea) {
      selectors[textarea.getAttribute("data-selector-group")] =
        textarea.value.split(/\r?\n/).map(function (line) { return line.trim(); }).filter(Boolean);
    });
    const result = await apiPost("/api/sites/update", {
      key: $("#configSite") ? $("#configSite").value : app.configKey,
      login_url: $("#configLoginUrl") ? $("#configLoginUrl").value.trim() : "",
      bind_url: $("#configBindUrl") ? $("#configBindUrl").value.trim() : "",
      login_cookie_names: ($("#configCookieNames") ? $("#configCookieNames").value : "")
        .split(",").map(function (value) { return value.trim(); }).filter(Boolean),
      selectors: selectors,
    });
    closeModal();
    toast("站点配置已保存", "success");
    await refreshState();
    return result;
  }

  function toast(message, type) {
    const stack = $("#toastStack");
    if (!stack) return;
    const element = document.createElement("div");
    element.className = "toast " + (type || "info");
    element.innerHTML = icon(type === "success" ? "check" : (type === "error" ? "alert" : "help")) +
      "<span>" + escapeHtml(message) + "</span>";
    stack.appendChild(element);
    setTimeout(function () {
      element.classList.add("leaving");
      setTimeout(function () { element.remove(); }, 220);
    }, 3600);
  }

  async function handleAction(action, element) {
    const id = Number(element.getAttribute("data-id") || 0);
    if (action === "open-config") {
      const key = element.getAttribute("data-site") || app.manualSite || "jd";
      await openSiteConfigModal(key);
      return;
    }
    if (action === "open-account-modal") { openAccountModal(); return; }
    if (action === "close-modal") { closeModal(); return; }
    if (action === "confirm-ok") {
      const callback = app.pendingConfirm;
      closeModal();
      if (callback) await callback();
      return;
    }
    if (action === "account-filter") {
      app.accountSiteFilter = element.getAttribute("data-site") || "all";
      updateAccountsView();
      return;
    }
    if (action === "manual-site") {
      app.manualSite = element.getAttribute("data-site") || "jd";
      ensureSelections();
      updateManualView();
      return;
    }
    if (action === "login-account") {
      await apiPost("/api/accounts/login", { id: id });
      toast("已打开登录窗口；登录成功后会保存 Cookie 并自动关闭", "info");
      await refreshState();
      return;
    }
    if (action === "refresh-account") {
      const result = await apiPost("/api/accounts/refresh", { id: id });
      toast("登录态检测：" + ((ACCOUNT_STATUS[result.status] || {}).label || result.status), result.status === "online" ? "success" : "warning");
      await refreshState();
      return;
    }
    if (action === "delete-account") {
      const account = app.state.accounts.find(function (item) { return item.id === id; });
      if (!account) return;
      confirmDialog("删除账号", "确定删除账号「" + account.name + "」吗？该账号在本机保存的登录 Cookie 也会一并删除。", "删除账号", "danger", async function () {
        await apiPost("/api/accounts/delete", { id: id });
        if (app.selectedAccountId === id) app.selectedAccountId = null;
        toast("账号已删除", "success");
        await refreshState();
      });
      return;
    }
    if (action === "login-selected" || action === "refresh-selected" || action === "delete-selected") {
      const account = manualSelectedAccount();
      if (!account) throw new Error("请先选择操作账号");
      const mapped = action === "login-selected" ? "login-account" : (action === "refresh-selected" ? "refresh-account" : "delete-account");
      await handleAction(mapped, { getAttribute: function (name) { return name === "data-id" ? String(account.id) : null; } });
      return;
    }
    if (action === "pick-file") {
      const input = $("#cardFileInput");
      if (input) input.click();
      return;
    }
    if (action === "queue-text") { await queueManualText(); return; }
    if (action === "bind-start") { await startBinding(); return; }
    if (action === "bind-stop") {
      await apiPost("/api/bind/stop", {});
      toast("已发送停止请求，当前卡处理完后退出", "warning");
      await refreshState();
      return;
    }
    if (action === "retry-orders") {
      const result = await apiPost("/api/bind/retry", {});
      toast(result.count ? "已将 " + result.count + " 条任务重新加入队列" : "没有可重试的失败/待验证任务", result.count ? "success" : "info");
      await refreshState();
      return;
    }
    if (action === "clear-orders") {
      confirmDialog("清空结果", "确定清空全部绑卡记录吗？此操作不能撤销。", "确认清空", "danger", async function () {
        const result = await apiPost("/api/orders/clear", {});
        toast("已清空 " + result.count + " 条记录", "success");
        await refreshState();
      });
      return;
    }
    if (action === "clear-order-filters") {
      app.orderSiteFilter = "all";
      app.orderStatusFilter = "all";
      app.orderQuery = "";
      const query = $("#orderQuery");
      if (query) query.value = "";
      updateOrdersView();
      return;
    }
    if (action === "export-csv") { window.location.href = "/api/export?format=csv"; return; }
    if (action === "export-xlsx") { window.location.href = "/api/export?format=xlsx"; return; }
    if (action === "lookup-search") {
      const input = $("#lookupInput");
      app.lookupQuery = input ? input.value.trim() : "";
      updateLookupView();
      return;
    }
  }

  document.addEventListener("click", function (event) {
    const actionElement = event.target.closest("[data-action]");
    if (actionElement) {
      event.preventDefault();
      if (actionElement.disabled) return;
      handleAction(actionElement.getAttribute("data-action"), actionElement).catch(function (error) {
        toast(error && error.message ? error.message : "操作失败", "error");
      });
      return;
    }
    const accountRow = event.target.closest("[data-account-row]");
    if (accountRow) {
      const accountId = Number(accountRow.getAttribute("data-account-row"));
      app.selectedAccountId = accountId;
      if (app.route === "accounts") updateAccountsView();
      if (app.route === "manual") {
        const account = app.state.accounts.find(function (item) { return item.id === accountId; });
        if (account) app.manualSite = account.site;
        updateManualView();
      }
      return;
    }
    if (event.target.matches("[data-modal-backdrop]")) closeModal();
  });

  document.addEventListener("change", function (event) {
    const target = event.target;
    if (target.id === "orderSiteFilter") {
      app.orderSiteFilter = target.value;
      updateOrdersView();
    } else if (target.id === "orderStatusFilter") {
      app.orderStatusFilter = target.value;
      updateOrdersView();
    } else if (target.id === "cardFileInput") {
      const file = target.files && target.files[0];
      target.value = "";
      if (file) {
        importCardFile(file).catch(function (error) {
          toast(error && error.message ? error.message : "文件导入失败", "error");
        });
      }
    } else if (target.id === "configSite") {
      openSiteConfigModal(target.value).catch(function (error) { toast(error.message, "error"); });
    }
  });

  document.addEventListener("input", function (event) {
    const target = event.target;
    if (target.id === "orderQuery") {
      app.orderQuery = target.value;
      updateOrdersView();
    } else if (target.id === "accountSearch") {
      updateAccountsView();
    } else if (target.id === "lookupInput") {
      app.lookupQuery = target.value.trim();
      updateLookupView();
    }
  });

  document.addEventListener("submit", function (event) {
    if (event.target.id === "accountForm") {
      event.preventDefault();
      saveAccountForm().catch(function (error) { toast(error.message, "error"); });
    } else if (event.target.id === "siteConfigForm") {
      event.preventDefault();
      saveSiteConfigForm().catch(function (error) { toast(error.message, "error"); });
    }
  });

  document.addEventListener("keydown", function (event) {
    if (event.key === "Escape" && $("#modalRoot").innerHTML) closeModal();
  });

  window.addEventListener("hashchange", renderCurrentPage);

  renderCurrentPage();
  refreshState();
  window.setInterval(refreshState, 1000);
})();
