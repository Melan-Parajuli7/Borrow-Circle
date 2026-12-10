// Display formatters shared by the dashboard pages.

export const parseDate = (value) => {
  if (!value) return null;
  if (value instanceof Date) {
    return Number.isNaN(value.getTime()) ? null : value;
  }
  let s = String(value).trim();
  if (!s) return null;
  if (/^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}(\.\d+)?$/.test(s)) {
    s = `${s.replace(" ", "T")}Z`;
  } else if (/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?$/.test(s)) {
    s = `${s}Z`;
  }
  const d = new Date(s);
  return Number.isNaN(d.getTime()) ? null : d;
};

export const formatDateTime = (value) => {
  const d = parseDate(value);
  if (!d) return "—";
  return d.toLocaleString(undefined, {
    year: "numeric",
    month: "short",
    day: "numeric",
    hour: "2-digit",
    minute: "2-digit",
  });
};

export const formatMessageTime = (value) => {
  const d = parseDate(value);
  if (!d) return "—";
  const now = new Date();
  const sameDay =
    d.getFullYear() === now.getFullYear() &&
    d.getMonth() === now.getMonth() &&
    d.getDate() === now.getDate();
  if (sameDay) {
    return d.toLocaleTimeString(undefined, {
      hour: "2-digit",
      minute: "2-digit",
    });
  }
  return d.toLocaleString(undefined, {
    month: "short",
    day: "numeric",
    hour: "2-digit",
    minute: "2-digit",
  });
};

export const formatDate = (value) => {
  const d = parseDate(value);
  if (!d) return "—";
  return d.toLocaleDateString(undefined, {
    year: "numeric",
    month: "short",
    day: "numeric",
  });
};

export const timeAgo = (value) => {
  const d = parseDate(value);
  if (!d) return "—";
  const seconds = Math.max(0, Math.round((Date.now() - d.getTime()) / 1000));
  if (seconds < 60) return "just now";
  const minutes = Math.round(seconds / 60);
  if (minutes < 60) return `${minutes}m ago`;
  const hours = Math.round(minutes / 60);
  if (hours < 24) return `${hours}h ago`;
  const days = Math.round(hours / 24);
  if (days < 30) return `${days}d ago`;
  return formatDate(d);
};

export const formatNumber = (value) =>
  new Intl.NumberFormat().format(Number(value) || 0);

// Money for the deposit / insurance columns. DECIMAL(10,2) comes back from the
// API as a number, so it only has to be formatted.
export const formatMoney = (value) => {
  const amount = Number(value) || 0;
  const fixed = amount.toFixed(2);
  return `Rs ${fixed.replace(/\B(?=(\d{3})+(?!\d))/g, ",")}`;
};

// Yes / no for the boolean payment flags.
export const formatPaid = (value) => (value ? "paid" : "unpaid");

export const truncate = (text, max = 60) => {
  if (!text) return "";
  return text.length > max ? `${text.slice(0, max)}…` : text;
};

export const titleCase = (text) =>
  String(text || "")
    .replace(/_/g, " ")
    .replace(/\b\w/g, (c) => c.toUpperCase());

// Badge tones: which colour a status/label should use.
const TONES = {
  // requests
  pending: "warning",
  approved: "success",
  rejected: "error",
  cancelled: "neutral",
  // loans
  active: "success",
  overdue: "error",
  returned: "neutral",
  awaiting_handover: "warning",
  on_loan: "success",
  // users
  admin: "primary",
  user: "neutral",
  // availability
  available: "success",
  unavailable: "error",
  // reviews
};

export const statusTone = (status) => TONES[status] ?? "neutral";

export const isAvailable = (item) => (item?.is_available ? "available" : "unavailable");