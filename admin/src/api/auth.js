import api, { clearAuthTokens, getStoredRefreshToken } from "./axios";

// Auth lives on /api/users (shared with the mobile app); cookies and bearer
// tokens both carry the session so cross-origin Workers deployments stay signed in.
export const login = (credentials) => api.post("/users/login", credentials);
export const logout = async () => {
  const refreshToken = getStoredRefreshToken();
  try {
    return await api.post(
      "/users/logout",
      refreshToken ? { refresh_token: refreshToken } : {},
    );
  } finally {
    clearAuthTokens();
  }
};
export const getMe = () => api.get("/users/me");
