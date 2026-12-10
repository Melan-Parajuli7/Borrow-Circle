import { useEffect, useRef, useState } from "react";
import { Link, useParams } from "react-router-dom";
import Card from "../../components/ui/Card";
import Button from "../../components/ui/Button";
import Input from "../../components/ui/Input";
import LoadingSpinner from "../../components/ui/LoadingSpinner";
import useApi from "../../hooks/useApi";
import useAuth from "../../hooks/useAuth";
import { getSupportChatMessages, sendSupportMessage } from "../../api/chats";
import { formatMessageTime, timeAgo } from "../../utils/format";
import styles from "../../styles/pages.module.css";

// Mirrors the DB check on messages.text
const MAX_LENGTH = 5000;

// One support conversation. Opening it marks the user's messages as read
// (server side), and the thread refreshes itself every few seconds so an
// admin watching the screen sees new messages arrive. The reply box at the
// bottom is how the admin answers: it posts to the same messages table the
// Flutter app writes to, so both sides of the thread stay in sync.
export default function SupportChatDetail() {
  const { id } = useParams();
  const { user: admin } = useAuth();
  const threadRef = useRef(null);

  const { data, loading, error, reload } = useApi(
    () => getSupportChatMessages(id, { page: 1, limit: 100 }),
    [id],
  );

  const [reply, setReply] = useState("");
  const [sending, setSending] = useState(false);
  const [sendError, setSendError] = useState(null);

  // Light polling while the screen is open.
  useEffect(() => {
    const timer = setInterval(reload, 5000);
    return () => clearInterval(timer);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [id]);

  const messages = data?.messages || [];

  // Auto-scroll to the newest message whenever a fetch returns new data.
  useEffect(() => {
    const thread = threadRef.current;
    if (thread) {
      thread.scrollTop = thread.scrollHeight;
    }
    // `data` identity changes only when a fetch completes.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [data]);

  const sendReply = async () => {
    const text = reply.trim();
    if (!text || sending) return;
    setSending(true);
    setSendError(null);
    try {
      await sendSupportMessage(id, text);
      // Optimistic: the input clears at once, the thread catches up on reload.
      setReply("");
      await reload();
    } catch (err) {
      setSendError(err?.message || "Could not send the reply");
    } finally {
      setSending(false);
    }
  };

  const onKeyDown = (event) => {
    // Enter sends, Shift+Enter adds a newline
    if (event.key === "Enter" && !event.shiftKey) {
      event.preventDefault();
      sendReply();
    }
  };

  return (
    <div className={styles.page}>
      <header className={styles["page-header"]}>
        <div>
          <h1 className={styles["page-title"]}>Support chat #{id}</h1>
          <p className={styles["page-subtitle"]}>
            <Link to="/support-chats">← Back to support chats</Link>
          </p>
        </div>
        <Button variant="ghost" size="sm" onClick={reload}>
          Refresh
        </Button>
      </header>

      {error && <div className="alert alert-error">{error}</div>}
      {sendError && <div className="alert alert-error">{sendError}</div>}

      <Card title="Conversation">
        <div className="stack">
          {loading && !data ? (
            <LoadingSpinner size={24} />
          ) : (
            <div className={styles["chat-thread"]} ref={threadRef}>
              {messages.length === 0 && (
                <p className="text-sm text-grey">No messages yet.</p>
              )}
              {messages.map((message) => {
                const mine = Number(message.sender_id) === Number(admin?.id);
                return (
                  <div
                    key={message.id}
                    className={`${styles["chat-bubble"]} ${
                      mine ? styles["chat-bubble-admin"] : ""
                    }`}
                  >
                    <div className={styles["chat-meta"]}>
                      {message.sender_name || (mine ? "Admin" : "User")} ·{" "}
                      {formatMessageTime(message.created_at)} ({timeAgo(message.created_at)})
                    </div>
                    <div>{message.text}</div>
                  </div>
                );
              })}
            </div>
          )}

          {/* ---- reply box ---- */}
          <div className={styles["chat-composer"]}>
            <Input
              value={reply}
              onChange={(event) => setReply(event.target.value)}
              onKeyDown={onKeyDown}
              placeholder="Type your reply…"
              maxLength={MAX_LENGTH}
              multiline
              rows={2}
            />
            <div className={styles["chat-composer-footer"]}>
              <span className="text-sm text-grey">
                {reply.length}/{MAX_LENGTH} characters · Enter to send
              </span>
              <Button
                size="sm"
                onClick={sendReply}
                disabled={!reply.trim() || sending}
              >
                {sending ? "Sending…" : "Send reply"}
              </Button>
            </div>
          </div>
        </div>
      </Card>
    </div>
  );
}