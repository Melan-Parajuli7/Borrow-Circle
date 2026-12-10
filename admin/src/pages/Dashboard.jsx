import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import Card from "../components/ui/Card";
import Badge from "../components/ui/Badge";
import { CellMain, Table } from "../components/ui/Table";
import Button from "../components/ui/Button";
import Icon from "../components/ui/icons";
import LoadingSpinner from "../components/ui/LoadingSpinner";
import useApi from "../hooks/useApi";
import { getDashboardStats } from "../api/admin";
import { listUsers } from "../api/users";
import { listItems } from "../api/items";
import { listRequests } from "../api/requests";
import { listLoans } from "../api/loans";
import { listReviews } from "../api/reviews";
import { listSupportChats } from "../api/chats";
import { formatDate, formatNumber, timeAgo } from "../utils/format";
import styles from "../styles/pages.module.css";

const ACTIVITY_FILTERS = [
  { id: "all", label: "All" },
  { id: "operations", label: "Operations" },
  { id: "community", label: "Community" },
  { id: "support", label: "Support & Reviews" },
];

const THEME_KEY = "bc_admin_theme";

export default function Dashboard() {
  const stats = useApi(() => getDashboardStats(), []);
  const users = useApi(() => listUsers({ page: 1, limit: 5 }), []);
  const items = useApi(() => listItems({ page: 1, limit: 5 }), []);
  const requests = useApi(() => listRequests({ page: 1, limit: 5 }), []);
  const loans = useApi(() => listLoans({ page: 1, limit: 5 }), []);
  const reviews = useApi(() => listReviews({ page: 1, limit: 5 }), []);
  const chats = useApi(() => listSupportChats({ page: 1, limit: 5 }), []);
  const [activityFilter, setActivityFilter] = useState("all");
  const [theme, setTheme] = useState(() => {
    const savedTheme = localStorage.getItem(THEME_KEY);
    return savedTheme === "dark" ? "dark" : "light";
  });

  useEffect(() => {
    document.documentElement.setAttribute("data-theme", theme);
    localStorage.setItem(THEME_KEY, theme);
  }, [theme]);

  const s = stats.data?.stats;
  const refreshAll = () => {
    [stats, users, items, requests, loans, reviews, chats].forEach(
      ({ reload }) => reload(),
    );
  };
  const errors = [stats, users, items, requests, loans, reviews, chats]
    .map(({ error }) => error)
    .filter(Boolean);

  const categories = {
    users: ["community"],
    items: ["operations", "community"],
    requests: ["operations"],
    loans: ["operations"],
    reviews: ["support"],
    chats: ["support"],
  };

  const showSection = (section) =>
    activityFilter === "all" || categories[section].includes(activityFilter);

  return (
    <div className={`${styles.page} ${styles["dashboard-page"]}`}>
      <header className={`${styles["page-header"]} ${styles["dashboard-header"]}`}>
        <div>
          <h1 className={styles["page-title"]}>Dashboard</h1>
          <p className={styles["page-subtitle"]}>
            Platform overview, quick shortcuts, and recent activity
          </p>
        </div>
        <Button
          variant="ghost"
          size="sm"
          className={styles["dashboard-refresh"]}
          onClick={refreshAll}
          disabled={[stats, users, items, requests, loans, reviews, chats].some(
            ({ loading }) => loading,
          )}
        >
          <Icon name="refresh" size={15} />
          Refresh
        </Button>
      </header>

      {errors.map((error, index) => (
        <div className="alert alert-error" role="alert" key={`${index}-${error}`}>
          {error}
        </div>
      ))}
      {!s && stats.loading && <LoadingSpinner size={32} />}

      {s && (
        <>
          <section className={styles["attention-bar"]} aria-label="Needs attention">
            <Icon name="bell" size={17} />
            <strong>Needs attention:</strong>
            {s.pending_requests > 0 ? (
              <Link to="/requests" className={styles["attention-link"]}>
                {formatNumber(s.pending_requests)} pending{" "}
                {s.pending_requests === 1 ? "request" : "requests"}
                <Icon name="arrowRight" size={13} />
              </Link>
            ) : null}
            {s.support_unread > 0 ? (
              <Link to="/support-chats" className={styles["attention-link"]}>
                {formatNumber(s.support_unread)} unread support{" "}
                {s.support_unread === 1 ? "message" : "messages"}
                <Icon name="arrowRight" size={13} />
              </Link>
            ) : null}
            {s.pending_requests === 0 && s.support_unread === 0 && (
              <span className={styles["attention-clear"]}>
                You’re all caught up
              </span>
            )}
          </section>

          <section className={styles["quick-card"]} aria-labelledby="quick-title">
            <h2 id="quick-title" className={styles["quick-title"]}>
              Quick workspace shortcuts
            </h2>
            <div className={styles["quick-grid"]}>
              <QuickLink
                to="/users"
                label="Users"
                icon="users"
                count={s.total_users}
              />
              <QuickLink
                to="/items"
                label="Items"
                icon="box"
                count={s.total_items}
              />
              <QuickLink
                to="/requests"
                label="Requests"
                icon="inbox"
                count={s.pending_requests}
                tone="warning"
              />
              <QuickLink
                to="/loans"
                label="Loans"
                icon="calendar"
                count={s.active_loans}
              />
              <QuickLink
                to="/reviews"
                label="Reviews"
                icon="star"
                count={s.total_reviews}
              />
              <QuickLink
                to="/support-chats"
                label="Support"
                icon="chat"
                count={s.support_unread}
                tone={s.support_unread > 0 ? "error" : "default"}
              />
              <button
                type="button"
                className={styles["quick-action"]}
                onClick={refreshAll}
                aria-label="Refresh dashboard data"
              >
                <Icon name="refresh" size={20} />
                <span>Refresh</span>
              </button>
              <button
                type="button"
                className={styles["quick-action"]}
                onClick={() => setTheme((value) => (value === "dark" ? "light" : "dark"))}
                aria-label={`Switch to ${theme === "dark" ? "light" : "dark"} theme`}
                aria-pressed={theme === "dark"}
              >
                <Icon name={theme === "dark" ? "sun" : "moon"} size={20} />
                <span>{theme === "dark" ? "Light UI" : "Dark UI"}</span>
              </button>
            </div>
          </section>

          <section className={styles["stats-grid"]} aria-label="Platform totals">
            <StatCard
              label="Users"
              value={s.total_users}
              hint={`${formatNumber(s.total_admins)} admins`}
              icon="users"
              tone="teal"
              to="/users"
            />
            <StatCard
              label="Items"
              value={s.total_items}
              hint={`${formatNumber(s.available_items)} available`}
              icon="box"
              tone="green"
              to="/items"
              progress={s.total_items ? (s.available_items / s.total_items) * 100 : 0}
            />
            <StatCard
              label="Active loans"
              value={s.active_loans}
              hint={`${formatNumber(s.returned_loans)} returned`}
              icon="calendar"
              tone="teal"
              to="/loans"
            />
            <StatCard
              label="Pending requests"
              value={s.pending_requests}
              hint={`${formatNumber(s.total_requests)} total`}
              icon="inbox"
              tone="amber"
              to="/requests"
            />
            <StatCard
              label="Reviews"
              value={s.total_reviews}
              hint={`${formatNumber(s.total_messages)} messages sent`}
              icon="star"
              tone="teal"
              to="/reviews"
            />
            <StatCard
              label="Support chats"
              value={s.support_chats}
              hint={s.support_unread > 0 ? `${formatNumber(s.support_unread)} unread` : "all read"}
              icon="chat"
              tone={s.support_unread > 0 ? "error" : "teal"}
              to="/support-chats"
            />
          </section>

          <section className={styles["recent-activity"]}>
            <div className={styles["activity-heading"]}>
              <h2>Recent activity</h2>
              <div className={styles["activity-tabs"]} role="group" aria-label="Filter recent activity">
                {ACTIVITY_FILTERS.map((filter) => (
                  <button
                    key={filter.id}
                    type="button"
                    className={
                      activityFilter === filter.id
                        ? styles["activity-tab-active"]
                        : styles["activity-tab"]
                    }
                    aria-pressed={activityFilter === filter.id}
                    onClick={() => setActivityFilter(filter.id)}
                  >
                    {filter.label}
                  </button>
                ))}
              </div>
            </div>

            <div className={styles["dashboard-tables"]}>
              {showSection("users") && (
                <DashboardSection title="Newest users" icon="users" to="/users">
                  <Table
                    rows={users.data?.users || []}
                    emptyMessage="No users yet."
                    columns={[
                      {
                        key: "full_name",
                        label: "Account",
                        render: (row) => <CellMain sub={row.email}>{row.full_name}</CellMain>,
                      },
                      { key: "role", label: "Role", render: (row) => <Badge>{row.role}</Badge> },
                      { key: "created_at", label: "Joined", render: (row) => formatDate(row.created_at) },
                      { key: "items_count", label: "Items", render: (row) => row.items_count ?? 0 },
                    ]}
                  />
                </DashboardSection>
              )}
              {showSection("items") && (
                <DashboardSection title="Newest items" icon="box" to="/items">
                  <Table
                    rows={items.data?.items || []}
                    emptyMessage="No items yet."
                    columns={[
                      { key: "title", label: "Listing", render: (row) => <CellMain sub={row.category || "—"}>{row.title}</CellMain> },
                      { key: "owner_name", label: "Owner" },
                      { key: "is_available", label: "Status", render: (row) => <Badge>{row.is_available ? "available" : "unavailable"}</Badge> },
                    ]}
                  />
                </DashboardSection>
              )}
              {showSection("requests") && (
                <DashboardSection title="Newest requests" icon="inbox" to="/requests">
                  <Table
                    rows={requests.data?.requests || []}
                    emptyMessage="No requests yet."
                    columns={[
                      { key: "item_title", label: "Item & requester", render: (row) => <CellMain sub={row.requester_name}>{row.item_title}</CellMain> },
                      { key: "status", label: "Status", render: (row) => <Badge>{row.status}</Badge> },
                      { key: "period", label: "Period", render: (row) => `${formatDate(row.start_date)} – ${formatDate(row.end_date)}` },
                    ]}
                  />
                </DashboardSection>
              )}
              {showSection("loans") && (
                <DashboardSection title="Newest loans" icon="calendar" to="/loans">
                  <Table
                    rows={loans.data?.loans || []}
                    emptyMessage="No loans yet."
                    columns={[
                      { key: "item_title", label: "Item & borrower", render: (row) => <CellMain sub={row.borrower_name}>{row.item_title}</CellMain> },
                      { key: "owner_name", label: "Owner" },
                      { key: "stage", label: "Stage", render: (row) => <Badge>{row.stage}</Badge> },
                    ]}
                  />
                </DashboardSection>
              )}
              {showSection("reviews") && (
                <DashboardSection title="Newest reviews" icon="star" to="/reviews">
                  <Table
                    rows={reviews.data?.reviews || []}
                    emptyMessage="No reviews yet."
                    columns={[
                      { key: "item_title", label: "Item & reviewer", render: (row) => <CellMain sub={row.reviewer_name}>{row.item_title}</CellMain> },
                      { key: "rating", label: "Rating", render: (row) => <span className={styles["review-rating"]}><Icon name="star" size={13} /> {row.rating}.0</span> },
                      { key: "comment", label: "Comment", render: (row) => row.comment || "—" },
                    ]}
                  />
                </DashboardSection>
              )}
              {showSection("chats") && (
                <DashboardSection title="Newest support chats" icon="chat" to="/support-chats">
                  <Table
                    rows={chats.data?.conversations || []}
                    emptyMessage="No support conversations yet."
                    columns={[
                      { key: "participant_name", label: "User", render: (row) => <CellMain sub={row.last_message || "No messages yet"}>{row.participant_name}</CellMain> },
                      { key: "unread_count", label: "Status", render: (row) => <Badge tone={row.unread_count > 0 ? "warning" : "success"}>{row.unread_count > 0 ? `${row.unread_count} unread` : "Read"}</Badge> },
                      { key: "last_message_at", label: "Activity", render: (row) => timeAgo(row.last_message_at || row.updated_at) },
                    ]}
                  />
                </DashboardSection>
              )}
            </div>
          </section>
        </>
      )}
    </div>
  );
}

function QuickLink({ to, label, icon, count, tone = "default" }) {
  return (
    <Link to={to} className={styles["quick-link"]}>
      <span className={styles["quick-icon-wrap"]}>
        <Icon name={icon} size={21} />
        {count > 0 && (
          <span
            className={[
              styles["quick-count"],
              styles[`quick-count-${tone}`],
            ]
              .filter(Boolean)
              .join(" ")}
          >
            {formatNumber(count)}
          </span>
        )}
      </span>
      <span>{label}</span>
    </Link>
  );
}

function StatCard({ label, value, hint, icon, tone, to, progress }) {
  return (
    <Link to={to} className={styles["stat-card"]}>
      <span className={styles["stat-card-top"]}>
        <span className={styles["stat-label"]}>{label}</span>
        <span className={`${styles["stat-icon"]} ${styles[`stat-icon-${tone}`]}`}>
          <Icon name={icon} size={17} />
        </span>
      </span>
      <span className={styles["stat-value"]}>{formatNumber(value)}</span>
      <span className={styles["stat-card-bottom"]}>
        <span className={styles["stat-hint"]}>{hint}</span>
        <Icon name="arrowRight" size={14} />
      </span>
      {progress !== undefined && (
        <span className={styles["stat-progress"]}>
          <span style={{ width: `${Math.min(100, progress)}%` }} />
        </span>
      )}
    </Link>
  );
}

function DashboardSection({ title, icon, to, children }) {
  return (
    <Card
      title={
        <span className={styles["dashboard-card-title"]}>
          <Icon name={icon} size={16} />
          {title}
        </span>
      }
      action={
        <Link className={styles["dashboard-view-all"]} to={to}>
          View all <Icon name="arrowRight" size={13} />
        </Link>
      }
      bodyClassName={styles["dashboard-card-body"]}
    >
      {children}
    </Card>
  );
}
