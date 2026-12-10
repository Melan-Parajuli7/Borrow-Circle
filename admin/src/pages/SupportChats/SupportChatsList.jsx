import { useState } from "react";
import { Link } from "react-router-dom";
import Input from "../../components/ui/Input";
import Badge from "../../components/ui/Badge";
import { CellMain, Table, Thumb } from "../../components/ui/Table";
import Pagination from "../../components/ui/Pagination";
import LoadingSpinner from "../../components/ui/LoadingSpinner";
import usePagination from "../../hooks/usePagination";
import useApi from "../../hooks/useApi";
import { listSupportChats } from "../../api/chats";
import { buildQuery } from "../../utils/helpers";
import { formatMessageTime, formatNumber, timeAgo, truncate } from "../../utils/format";
import styles from "../../styles/pages.module.css";

// Support threads only: conversations where an admin takes part.
// Private user-to-user chats are never listed here.
export default function SupportChatsList() {
  const pagination = usePagination();
  const [search, setSearch] = useState("");
  const [unreadOnly, setUnreadOnly] = useState(false);

  const query = buildQuery(pagination.queryParams());

  const { data, loading, error } = useApi(
    () => listSupportChats(query),
    [pagination.page, pagination.limit],
  );

  // The support-chats endpoint is paginated server-side without a search
  // parameter, so both the search term and the "unread only" toggle filter
  // the rows on the current page.
  const term = search.trim().toLowerCase();
  const rows = (data?.conversations || []).filter(
    (row) =>
      (!term ||
        String(row.participant_name || "")
          .toLowerCase()
          .includes(term) ||
        String(row.participant_email || "")
          .toLowerCase()
          .includes(term)) &&
      (!unreadOnly || row.unread_count > 0),
  );

  return (
    <div className={styles.page}>
      <header className={styles["page-header"]}>
        <div>
          <h1 className={styles["page-title"]}>Support chats</h1>
          <p className={styles["page-subtitle"]}>
            {data
              ? `${formatNumber(data.total)} registered user chats with admin (open anytime)`
              : "Loading conversations…"}
          </p>
        </div>
      </header>

      <form
        className={styles.filters}
        onSubmit={(event) => {
          event.preventDefault();
          pagination.reset();
        }}
      >
        <Input
          className={styles["field-search"]}
          label="Search"
          name="search"
          placeholder="User name…"
          value={search}
          onChange={(event) => {
            setSearch(event.target.value);
            pagination.reset();
          }}
        />
        <label className="row" style={{ paddingBottom: 10 }}>
          <input
            type="checkbox"
            checked={unreadOnly}
            onChange={(event) => setUnreadOnly(event.target.checked)}
          />
          <span className="text-sm">Unread only</span>
        </label>
      </form>

      {error && <div className="alert alert-error">{error}</div>}
      {loading && !data && <LoadingSpinner size={28} />}

      <Table
        rows={rows}
        emptyMessage="No support conversations match your filters."
        columns={[
          {
            key: "participant_name",
            label: "User",
            render: (row) => (
              <div className="row" style={{ gap: 10 }}>
                <Thumb src={row.participant_avatar} alt={row.participant_name} />
                <CellMain sub={row.participant_email || undefined}>
                  {row.participant_name}
                </CellMain>
              </div>
            ),
          },
          {
            key: "last_message",
            label: "Last message",
            render: (row) => (
              <span className="text-sm text-grey">
                {row.last_message
                  ? truncate(row.last_message, 70)
                  : "No messages yet"}
              </span>
            ),
          },
          {
            key: "last_message_at",
            label: "Last activity",
            render: (row) => {
              const ts = row.last_message_at || row.updated_at;
              return (
                <span title={formatMessageTime(ts)}>
                  {formatMessageTime(ts)} · {timeAgo(ts)}
                </span>
              );
            },
          },
          {
            key: "unread_count",
            label: "Unread",
            render: (row) =>
              row.unread_count > 0 ? (
                <Badge tone="error">{row.unread_count} new</Badge>
              ) : (
                <span className="text-sm text-grey">—</span>
              ),
          },
          {
            key: "actions",
            label: "Actions",
            render: (row) => (
              <Link className="text-sm" to={`/support-chats/${row.id}`}>
                Open
              </Link>
            ),
          },
        ]}
      />

      <Pagination
        page={data?.page || pagination.page}
        totalPages={data?.totalPages || 1}
        total={data?.total || 0}
        onChange={pagination.setPage}
      />
    </div>
  );
}