import axios from "axios";

const ACCESS_TOKEN_KEY = "bc_admin_access_token";
const REFRESH_TOKEN_KEY = "bc_admin_refresh_token";

export const getStoredAccessToken = () => localStorage.getItem(ACCESS_TOKEN_KEY);
export const getStoredRefreshToken = () => localStorage.getItem(REFRESH_TOKEN_KEY);

export const saveAuthTokens = (payload) => {
  const accessToken = payload?.access_token || payload?.accessToken;
  const refreshToken = payload?.refresh_token || payload?.refreshToken;
  if (accessToken) localStorage.setItem(ACCESS_TOKEN_KEY, accessToken);
  if (refreshToken) localStorage.setItem(REFRESH_TOKEN_KEY, refreshToken);
};

export const clearAuthTokens = () => {
  localStorage.removeItem(ACCESS_TOKEN_KEY);
  localStorage.removeItem(REFRESH_TOKEN_KEY);
};

// Sends httpOnly cookies where same-site allows them AND attaches Bearer
// tokens so cross-origin Cloudflare Workers deployments work even when a
// browser restricts third-party cookies.
const api = axios.create({
  baseURL: import.meta.env.VITE_API_URL || "http://localhost:3000/api",
  withCredentials: true,
  headers: { "Content-Type": "application/json" },
});

api.interceptors.request.use((config) => {
  const token = getStoredAccessToken();
  if (token && !config.headers.Authorization) {
    config.headers.Authorization = `Bearer ${token}`;
  }
  return config;
});

// One refresh call shared by every request that hits an expired token.
let refreshPromise = null;

const refreshSession = () => {
  if (!refreshPromise) {
    const refreshToken = getStoredRefreshToken();
    refreshPromise = axios
      .post(
        `${api.defaults.baseURL}/users/refresh`,
        refreshToken ? { refresh_token: refreshToken } : {},
        { withCredentials: true },
      )
      .then((res) => {
        saveAuthTokens(res.data);
        return res;
      })
      .catch((err) => {
        clearAuthTokens();
        throw err;
      })
      .finally(() => {
        refreshPromise = null;
      });
  }
  return refreshPromise;
};

const isAuthEndpoint = (url = "") =>
  url.includes("/users/login") ||
  url.includes("/users/refresh") ||
  url.includes("/users/logout");

// The API answers 401 with code "TOKEN_EXPIRED" when the access token aged
// out: refresh once (new cookies / tokens) and replay the original request.
api.interceptors.response.use(
  (response) => {
    if (response.config?.url?.includes("/users/login")) {
      saveAuthTokens(response.data);
    }
    return response;
  },
  async (error) => {
    const config = error.config || {};
    const status = error.response?.status;
    const expired = error.response?.data?.code === "TOKEN_EXPIRED";

    if (
      status === 401 &&
      expired &&
      !config._retried &&
      !isAuthEndpoint(config.url)
    ) {
      config._retried = true;
      try {
        await refreshSession();
        if (config.headers) {
          delete config.headers.Authorization;
        }
        return api(config);
      } catch {
        // refresh token is dead too — the UI falls back to the login screen
      }
    }
    return Promise.reject(error);
  },
);

// Turns any thrown error into a short human message for banners.
export const errorMessage = (error) =>
  error?.response?.data?.message ||
  error?.message ||
  "Something went wrong. Please try again.";

export default api;
