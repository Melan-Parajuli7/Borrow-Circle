import { NavLink } from "react-router-dom";
import useAuth from "../../hooks/useAuth";
import Icon from "./icons";
import styles from "../layout/layout.module.css";

// Primary navigation. `collapsed` shrinks the sidebar to an icon rail
// (labels hide, active items keep their highlight). `supportBadge` shows
// unread support messages. `onNavigate` closes the mobile drawer.
const NAV_GROUPS = [
  {
    label: "Overview",
    items: [{ to: "/dashboard", label: "Dashboard", icon: "dashboard" }],
  },
  {
    label: "Platform",
    items: [
      { to: "/users", label: "Users", icon: "users" },
      { to: "/items", label: "Items", icon: "box" },
      { to: "/requests", label: "Requests", icon: "inbox" },
      { to: "/loans", label: "Loans", icon: "calendar" },
    ],
  },
  {
    label: "Moderation & Support",
    items: [
      { to: "/reviews", label: "Reviews", icon: "star" },
      { to: "/support-chats", label: "Support chats", icon: "chat" },
    ],
  },
];

export default function Sidebar({
  collapsed = false,
  mobileOpen = false,
  onNavigate,
  onToggleCollapse,
  requestBadge = 0,
  supportBadge = 0,
}) {
  const { user, logout } = useAuth();

  return (
    <aside
      className={[
        styles.sidebar,
        collapsed ? styles["sidebar-collapsed"] : "",
        mobileOpen ? styles["sidebar-mobile-open"] : "",
      ]
        .filter(Boolean)
        .join(" ")}
    >
      <div className={styles["sidebar-brand"]}>
        <img
          src="/borrowcircle-logo.jpeg"
          alt=""
          className={styles["sidebar-logo"]}
        />
        {!collapsed && (
          <div className={styles["sidebar-brand-text"]}>
            <div className={styles["sidebar-title"]}>BorrowCircle</div>
            <div className={styles["sidebar-subtitle"]}>Admin Dashboard</div>
          </div>
        )}
        <button
          type="button"
          className={styles["sidebar-collapse-btn"]}
          onClick={onToggleCollapse}
          title={collapsed ? "Expand sidebar" : "Collapse sidebar"}
          aria-label={collapsed ? "Expand sidebar" : "Collapse sidebar"}
        >
          <Icon name="chevron" size={16} />
        </button>
      </div>

      <nav className={styles["sidebar-nav"]}>
        {NAV_GROUPS.map((group) => (
          <div className={styles["nav-group"]} key={group.label}>
            {!collapsed && (
              <span className={styles["nav-group-label"]}>{group.label}</span>
            )}
            {group.items.map((item) => (
              <NavLink
                key={item.to}
                to={item.to}
                end={item.to === "/dashboard"}
                className={({ isActive }) =>
                  `${styles["nav-link"]} ${isActive ? styles["nav-link-active"] : ""}`
                }
                title={collapsed ? item.label : undefined}
                onClick={onNavigate}
              >
                <Icon name={item.icon} />
                {!collapsed && <span className={styles["nav-label"]}>{item.label}</span>}
                {item.to === "/requests" && requestBadge > 0 && (
                  <span className={styles["nav-badge"]}>{requestBadge}</span>
                )}
                {item.to === "/support-chats" && supportBadge > 0 && (
                  <span className={styles["nav-badge"]}>{supportBadge}</span>
                )}
              </NavLink>
            ))}
          </div>
        ))}
      </nav>

      <div className={styles["sidebar-footer"]}>
        <div className={styles["sidebar-account"]}>
          <div className={styles["sidebar-account-avatar"]}>
            {(user?.full_name || "A").slice(0, 1).toUpperCase()}
          </div>
          {!collapsed && (
            <div className={styles["sidebar-account-text"]}>
              <span>{user?.full_name || "Admin"}</span>
              <small>Administrator</small>
            </div>
          )}
        </div>
        <button
          type="button"
          className={styles["sidebar-logout"]}
          onClick={logout}
          title="Sign out"
        >
          <Icon name="logout" size={16} />
          {!collapsed && <span>Sign out</span>}
        </button>
      </div>
    </aside>
  );
}