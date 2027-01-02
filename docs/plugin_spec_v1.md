# ChillEast 热插拔插件规范 v1

本文档定义自在东湖（ChillEast）热插拔插件（`.ceplug` / `.zip`）的包格式、Manifest Schema、全局扫码分发（`ScanRouter`）、受控 JS Bridge API 以及宿主安全边界。

> 设计目标：主 App 只提供通用插件容器、全局扫码分发与受控能力桥接，**不包含**任何第三方商业服务的私有协议或业务代码；第三方扩展以独立包形式由用户自行导入、启用、禁用或卸载。

---

## 1. 插件包格式（`.ceplug` / `.zip`）

插件是一个标准 ZIP 压缩包，推荐使用 `.ceplug` 后缀（同时兼容 `.zip`）。根目录下至少包含 `manifest.json` 和入口文件：

```text
my-plugin.ceplug
├── manifest.json       # 必填：元信息、权限、域名/Scheme 白名单、扫码规则
├── index.html          # 必填：entry 指定的入口 HTML 文件（相对路径）
├── app.js              # 可选：插件脚本
├── icon.png            # 可选：插件图标
└── ...                 # 其他静态资源
```

解压安全约束：
- 禁止绝对路径、反斜杠或包含 `..` 的路径（防 Zip Slip）。
- 仅允许解压常规文件到宿主沙箱目录 `appDocs/plugins/<plugin_id>/`。
- 单个压缩包解压后总量受限（默认上限 `20 MB`）。

---

## 2. `manifest.json` Schema v1

```json
{
  "manifestVersion": 1,
  "id": "org.example.hello",
  "name": "Hello 示例插件",
  "version": "1.0.0",
  "description": "演示扫码分发与宿主桥接的最小插件。",
  "author": "Community",
  "minAppVersion": "1.2.14",
  "entry": "index.html",
  "icon": "icon.png",
  "permissions": [
    "storage",
    "http",
    "external_launch"
  ],
  "allowedDomains": [
    "api.example.com"
  ],
  "allowedSchemes": [
    "https",
    "alipays"
  ],
  "scanRules": [
    {
      "id": "hello-qr",
      "label": "示例二维码",
      "priority": 100,
      "prefix": "chilleast-demo://",
      "pattern": "^chilleast-demo://([A-Za-z0-9_-]+)$"
    }
  ]
}
```

### 字段说明

| 字段 | 类型 | 必填 | 说明 |
| :--- | :--- | :---: | :--- |
| `manifestVersion` | `int` | 是 | 当前固定为 `1`。 |
| `id` | `string` | 是 | 插件唯一标识，仅允许小写字母、数字、`.`、`_`、`-`，长度 3–64（如 `org.example.hello`）。 |
| `name` | `string` | 是 | 展示名称（1–40 字符）。 |
| `version` | `string` | 是 | 语义化版本号（如 `1.0.0`）。 |
| `description` | `string` | 否 | 简短功能说明。 |
| `author` | `string` | 否 | 作者名称。 |
| `minAppVersion` | `string` | 否 | 最低兼容宿主版本。 |
| `entry` | `string` | 是 | 入口相对路径；`ui: "h5"` 时为 HTML 文件（如 `index.html`），`ui: "xml"` 时为无头 JS 文件（如 `main.js`）。 |
| `ui` | `string` | 否 | 渲染模式：`"h5"`（默认，WebView 自绘页面）或 `"xml"`（无头 JS + 宿主 Flutter 原生组件渲染 XML）。 |
| `icon` | `string` | 否 | 图标相对路径。 |
| `repo` | `string` | 否 | GitHub 仓库（如 `owner/repo`）；若仓库添加 `ceplug` topic 并在 Release 上传 `.ceplug`，可在「发现插件」页直接拉取并支持每日自动更新。 |
| `permissions` | `string[]` | 否 | 声明申请的宿主能力：`storage`、`http`、`external_launch`、`ble`、`notify`。 |
| `allowedDomains` | `string[]` | 否 | `http` 能力可访问的域名白名单（精确匹配或子域匹配，如 `api.example.com`）。 |
| `allowedSchemes` | `string[]` | 否 | `external_launch` 允许唤起的外部 URI Scheme 白名单（小写字母开头）。 |
| `allowedBleServices` | `string[]` | 否 | `ble` 能力允许扫描/访问的 GATT Service UUID 白名单（留空时不限制服务 UUID）。 |
| `scanRules` | `object[]` | 否 | 注册到全局扫一扫的匹配规则列表。 |
| `entries` | `object[]` | 否 | 注册到宿主 UI（目前支持「功能」页）的快捷入口列表。 |

### `entries[]` 字段

| 字段 | 类型 | 必填 | 说明 |
| :--- | :--- | :---: | :--- |
| `id` | `string` | 是 | 入口标识（插件内唯一）。 |
| `title` | `string` | 是 | 展示名称。 |
| `location` | `string` | 否 | 目标位置，默认 `"functions"`（功能页「已安装插件」分组）。 |
| `icon` | `string` | 否 | 图标名（如 `local_laundry_service`、`water_drop`、`bolt`、`qr_code_scanner`、`build`、`shopping_bag`、`apps`）。 |

### `scanRules[]` 字段

| 字段 | 类型 | 必填 | 说明 |
| :--- | :--- | :---: | :--- |
| `id` | `string` | 是 | 规则标识（插件内唯一）。 |
| `label` | `string` | 是 | 命中多个插件时展示给用户的动作名称。 |
| `priority` | `int` | 否 | 优先级，数值越大越靠前，默认 `0`。 |
| `prefix` | `string` | 否 | 字符串前缀匹配（与 `pattern` 至少提供一个）。 |
| `pattern` | `string` | 否 | 受限正则表达式（长度上限 256 字符）；若同时提供 `prefix` 和 `pattern`，须同时满足。 |

---

## 3. 全局扫码分发（`ScanRouter`）

1. 全局扫一扫获得原始字符串 `raw`。
2. `ScanRouter` 按 `priority` 降序遍历所有**内置处理器**和**已启用插件**的 `scanRules`：
   - **命中 1 条**：直接打开对应处理器/插件容器，并注入 `scanPayload`（包含 `raw`、`ruleId`、`groups`）。
   - **命中多条**：弹出选择器，由用户决定交给哪个插件处理。
   - **0 条命中**：兜底展示原文，提供复制或（若是 `http/https`）外部打开选项。
3. 插件禁用或卸载时，其 `scanRules` 立即从 `ScanRouter` 注销，零重启生效。

---

## 4. JS Bridge API（`window.chilleast`）

插件页面运行在受控 `InAppWebView` 容器中，宿主会注入 `window.chilleast` 对象，所有异步方法均返回 `Promise`：

```js
// 1. 获取宿主上下文（含本次扫码触发信息）
const ctx = await window.chilleast.getContext();
// {
//   pluginId: "org.example.hello",
//   pluginVersion: "1.0.0",
//   appVersion: "1.2.14",
//   isDark: false,
//   locale: "zh",
//   scanPayload: { raw: "...", ruleId: "hello-qr", groups: ["abc"] } | null
// }

// 2. 插件独立 KV 存储（需要 permission: "storage"）
await window.chilleast.storage.set("key", "value");
const val = await window.chilleast.storage.get("key"); // string | null
await window.chilleast.storage.remove("key");

// 3. 受控 HTTP 代理（需要 permission: "http"，且域名命中 allowedDomains）
const res = await window.chilleast.http.request({
  url: "https://api.example.com/status",
  method: "GET",
  headers: { "Accept": "application/json" },
  body: null,
  timeoutMs: 10000
});
// { status: 200, headers: { ... }, body: "..." }

// 4. 受控外部跳转（需要 permission: "external_launch"，且命中 allowedSchemes）
// 宿主会弹窗要求用户二次确认后才拉起外部 App
const opened = await window.chilleast.externalLaunch("alipays://platformapi/startapp?...");

// 5. 蓝牙 BLE 桥接（需要 permission: "ble"；关闭插件时自动断连并取消订阅）
const supported = await window.chilleast.ble.isSupported();
const devices = await window.chilleast.ble.scan({ serviceUuids: [], timeoutMs: 5000 });
const services = await window.chilleast.ble.connect({ deviceId: devices[0].id });
await window.chilleast.ble.subscribe({ deviceId, serviceUuid, characteristicUuid });
window.addEventListener("chilleast-ble-notify", (e) => {
  // e.detail = { deviceId, serviceUuid, characteristicUuid, hex }
});
const valHex = await window.chilleast.ble.read({ deviceId, serviceUuid, characteristicUuid });
await window.chilleast.ble.write({ deviceId, serviceUuid, characteristicUuid, hex: "aabbcc", withoutResponse: false });
await window.chilleast.ble.unsubscribe({ deviceId, serviceUuid, characteristicUuid });
await window.chilleast.ble.disconnect({ deviceId });

// 6. 声明式通知快捷操作（需要 permission: "notify"；带 actionHttp 时还需 "http" 与 allowedDomains）
await window.chilleast.notify.show({
  id: "active-shower",
  title: "正在用水",
  body: "点击按钮可直接结束使用",
  ongoing: true,
  actionLabel: "结束使用",
  actionHttp: { method: "POST", url: "https://api.example.com/stop", body: "..." }
});
await window.chilleast.notify.dismiss("active-shower");

// 7. XML 原生声明式渲染（仅 ui: "xml" 时有效；H5 模式可忽略）
window.chilleast.render(`<page gap="12"><card><text style="title">Hello</text></card></page>`);
window.chilleast.onEvent((evt) => {
  // evt = { type: "tap"|"change"|"input"|"select"|"tab", action, value, data, inputs }
});

// 8. 主动拉起宿主扫一扫（返回扫描结果字符串或 null）
const scannedRaw = await window.chilleast.scan();

// 9. 轻提示与关闭容器
await window.chilleast.ui.toast("操作成功");
await window.chilleast.close();
```

---

## 5. 安全与隔离边界

1. **会话绝对隔离**：宿主 HTTP 代理使用独立的裸 `Dio` 实例，**不会**附带校园 CAS 登录态、`CookieJar`、`TGC=TGT-` 或任何主 App 鉴权头。
2. **存储绝对隔离**：插件 KV 使用独立命名空间 `plugin_kv:<plugin_id>:`，卸载时自动清除；插件无权读取主 App 的 `flutter_secure_storage` 或其他插件数据。
3. **白名单最小权限**：
   - 未声明 `http` 或目标域名不在 `allowedDomains` → 直接拒绝请求。
   - 未声明 `external_launch` 或目标 Scheme 不在 `allowedSchemes` → 直接拒绝跳转。
   - 允许跳转的外部 URI（尤其是非 `http/https` Scheme，如 `alipays://`）必须经宿主弹窗向用户展示插件名称与目标协议并确认。
4. **域名匹配防绕过**：仅允许精确匹配或 `.` 边界的子域匹配（例如允许 `example.com` 时，匹配 `example.com` 和 `api.example.com`，**拒绝** `evil-example.com`）。
5. **故障隔离**：插件脚本异常、网络超时或越权调用仅在插件容器内返回错误，不影响主 App 课表、成绩等核心功能。

---

## 6. 最小 Hello World 示例

`index.html`:

```html
<!doctype html>
<html lang="zh-CN">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>Hello 插件</title>
</head>
<body>
  <h3>Hello ChillEast Plugin</h3>
  <pre id="out">加载中...</pre>
  <button id="save">写入插件存储</button>
  <script>
    async function boot() {
      const ctx = await window.chilleast.getContext();
      const saved = await window.chilleast.storage.get("last");
      document.getElementById("out").textContent = JSON.stringify({ ctx, saved }, null, 2);
      document.getElementById("save").onclick = async () => {
        const val = ctx.scanPayload ? ctx.scanPayload.raw : new Date().toISOString();
        await window.chilleast.storage.set("last", val);
        await window.chilleast.ui.toast("已保存: " + val);
      };
    }
    window.addEventListener("chilleast-ready", boot);
    if (window.chilleast) boot();
  </script>
</body>
</html>
```
