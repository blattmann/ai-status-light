let viewport = document.querySelector('meta[name="viewport"]');
if (!viewport) {
  viewport = document.createElement("meta");
  viewport.name = "viewport";
  document.head.append(viewport);
}
viewport.content = "width=device-width, initial-scale=1, viewport-fit=cover";

const params = new URLSearchParams(window.location.search);
const isEmbedded = params.get("embed") === "1";
const root = document.documentElement;
root.classList.toggle("embed-mode", isEmbedded);
root.dataset.embed = String(isEmbedded);

const states = {
  off: {
    label: "Off",
    detail: "No active agent status",
    endpoint: "/button/Off/press",
  },
  red: {
    label: "Needs you",
    detail: "Input or confirmation required",
    endpoint: "/button/Needs%20You%20-%20Red/press",
  },
  yellow: {
    label: "Working",
    detail: "The agent is working",
    endpoint: "/button/Working%20-%20Yellow/press",
  },
  green: {
    label: "Done",
    detail: "The agent has finished",
    endpoint: "/button/Done%20-%20Green/press",
  },
};

const originalApp = document.querySelector("esp-app");
const dashboard = document.createElement("main");
dashboard.className = "dashboard";
dashboard.innerHTML = `
  <p class="eyebrow" data-dashboard-name>AI Status Light</p>
  <h1>Status</h1>
  <div class="signal" role="img" aria-label="Traffic light: Off">
    <div class="lamp lamp-red" aria-hidden="true"></div>
    <div class="lamp lamp-yellow" aria-hidden="true"></div>
    <div class="lamp lamp-green" aria-hidden="true"></div>
  </div>
  <div class="status-panel">
    <div class="status-copy" aria-live="polite">
      <strong>Off</strong>
      <span>No active agent status</span>
    </div>
    <div class="controls" aria-label="Set status">
      <button class="control" type="button" data-set-state="red">Needs you</button>
      <button class="control" type="button" data-set-state="yellow">Working</button>
      <button class="control" type="button" data-set-state="green">Done</button>
      <button class="control" type="button" data-set-state="off">Off</button>
    </div>
    <div class="connection" data-connected="false">Connecting</div>
  </div>
`;

if (originalApp) {
  originalApp.replaceWith(dashboard);
} else {
  document.body.append(dashboard);
}

const signal = dashboard.querySelector(".signal");
const dashboardName = dashboard.querySelector("[data-dashboard-name]");
const statusLabel = dashboard.querySelector(".status-copy strong");
const statusDetail = dashboard.querySelector(".status-copy span");
const connection = dashboard.querySelector(".connection");
const controls = [...dashboard.querySelectorAll("[data-set-state]")];

function setState(nextState) {
  const state = String(nextState || "")
    .trim()
    .toLowerCase();
  if (!states[state]) return;

  document.body.dataset.state = state;
  statusLabel.textContent = states[state].label;
  statusDetail.textContent = states[state].detail;
  signal.setAttribute("aria-label", `Traffic light: ${states[state].label}`);
  controls.forEach((button) => {
    button.setAttribute(
      "aria-pressed",
      String(button.dataset.setState === state),
    );
  });
  updateFavicon(state);
}

function updateFavicon(state) {
  const isRed = state === "red";
  const isYellow = state === "yellow";
  const isGreen = state === "green";
  const isOff = state === "off";

  const svg = `
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
      <defs>
        <style>
          .favicon-red {
            animation: favicon-red-flash 2s linear infinite;
          }
          .favicon-yellow {
            animation: favicon-yellow-pulse 1.35s ease-in-out infinite;
          }
          @keyframes favicon-red-flash {
            0%, 7.4%, 15%, 22.4% { fill: #ff3541; filter: drop-shadow(0 0 9px rgba(255, 53, 65, 0.9)); }
            7.5%, 14.9%, 22.5%, 100% { fill: #17191c; filter: none; }
          }
          @keyframes favicon-yellow-pulse {
            50% { filter: brightness(0.68); }
          }
        </style>
      </defs>
      <rect x="12" y="2" width="40" height="60" rx="13" fill="#111316"/>
      <circle class="${isRed ? "favicon-red" : ""}" cx="32" cy="16" r="9" fill="${isRed ? "#ff3541" : isOff || isYellow || isGreen ? "#24272b" : "#24272b"}"/>
      <circle class="${isYellow ? "favicon-yellow" : ""}" cx="32" cy="32" r="9" fill="${isYellow ? "#ffc11c" : isOff || isRed || isGreen ? "#24272b" : "#24272b"}"/>
      <circle cx="32" cy="48" r="9" fill="${isGreen ? "#36db75" : "#24272b"}"/>
    </svg>
  `;

  let favicon = document.querySelector('link[rel="icon"]');
  if (!favicon) {
    favicon = document.createElement("link");
    favicon.rel = "icon";
    document.head.append(favicon);
  }
  favicon.type = "image/svg+xml";
  favicon.href = `data:image/svg+xml,${encodeURIComponent(svg)}`;
}

async function sendState(state) {
  const button = controls.find((item) => item.dataset.setState === state);
  const endpoint = String(states[state].endpoint);
  button.disabled = true;
  try {
    const response = await fetch(endpoint, { method: "POST" });
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
    setState(state);
  } catch (error) {
    statusDetail.textContent = `Could not reach the light (${error.message})`;
  } finally {
    button.disabled = false;
  }
}

controls.forEach((button) => {
  button.addEventListener("click", () => sendState(button.dataset.setState));
});

setState("off");

const events = new EventSource("/events");
events.addEventListener("open", () => {
  connection.dataset.connected = "true";
  connection.textContent = "Live";
});
events.addEventListener("error", () => {
  connection.dataset.connected = "false";
  connection.textContent = "Reconnecting";
});
events.addEventListener("state", (event) => {
  try {
    const data = JSON.parse(event.data);
    const identity = `${data.id || ""} ${data.name || ""}`.toLowerCase();
    if (
      identity.includes("current_status") ||
      identity.includes("current status")
    ) {
      setState(data.state ?? data.value);
    } else if (
      identity.includes("dashboard_page_title") ||
      identity.includes("dashboard page title")
    ) {
      document.title = data.state ?? data.value ?? "AI Status Light";
    } else if (
      identity.includes("dashboard_display_name") ||
      identity.includes("dashboard display name")
    ) {
      dashboardName.textContent = data.state ?? data.value ?? "AI Status Light";
    }
  } catch (_) {
    // Ignore unrelated or malformed event payloads; EventSource reconnects itself.
  }
});
