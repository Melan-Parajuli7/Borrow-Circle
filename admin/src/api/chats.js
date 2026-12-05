import api from "./axios";

// Only support threads (an admin takes part) are ever returned here.
export const listSupportChats = (params) =>
  api.get("/admin/support-chats", { params });
export const startSupportChat = (userId) =>
  api.post("/admin/support-chats", { user_id: userId });
export const getSupportChatMessages = (id, params) =>
  api.get(`/admin/support-chats/${id}/messages`, { params });

// Admin reply. Uses the same endpoint the Flutter app uses for its side of the
// thread, so both apps write to the same messages table.
export const sendSupportMessage = (id, text) =>
  api.post(`/admin/support-chats/${id}/messages`, { text });
