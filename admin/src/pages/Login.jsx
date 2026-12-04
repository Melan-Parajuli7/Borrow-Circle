import { useEffect, useState } from "react";
import { Navigate, useLocation } from "react-router-dom";
import useAuth from "../hooks/useAuth";
import Button from "../components/ui/Button";
import Input from "../components/ui/Input";
import Icon from "../components/ui/icons";
import { errorMessage } from "../api/axios";
import styles from "../styles/pages.module.css";

export default function Login() {
  const { user, isAdmin, login, logout } = useAuth();
  const location = useLocation();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [showPassword, setShowPassword] = useState(false);
  const [error, setError] = useState(null);
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    document.documentElement.setAttribute("data-theme", "light");
    localStorage.setItem("bc_admin_theme", "light");
  }, []);

  // Already signed in as admin? Skip the form.
  if (user && isAdmin) {
    return <Navigate to={location.state?.from || "/dashboard"} replace />;
  }

  const onSubmit = async (event) => {
    event.preventDefault();
    setError(null);
    setLoading(true);
    try {
      const signedIn = await login({ email: email.trim(), password });

      // Members who are not admins authenticate fine, but this portal is
      // admins-only: end their session and explain why.
      if (signedIn?.role !== "admin") {
        await logout();
        setPassword("");
        setError(
          "Only BorrowCircle administrators can sign in through this portal. This account does not have admin access.",
        );
      }
      // admins are redirected by the check at the top on the next render
    } catch (err) {
      setError(errorMessage(err));
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className={styles["login-page"]}>
      <main className={styles["login-shell"]}>
        <div className={styles["login-banner"]}>
          <img
            src="/login-campus.jpg"
            alt="Students connecting on campus"
          />
        </div>

        <img
          src="/borrowcircle-logo.jpeg"
          alt="BorrowCircle"
          className={styles["login-logo"]}
        />
        <div className={styles["login-badge"]}>Admin Portal</div>

        <section className={styles["login-content"]}>
          <header className={styles["login-form-head"]}>
            <h1 className={styles["login-form-title"]}>Welcome back</h1>
            <p className={styles["login-form-text"]}>
              Sign in to manage BorrowCircle.
            </p>
          </header>

          {error && (
            <div className={styles["login-error"]} role="alert">
              <Icon name="alert" size={16} />
              <span>{error}</span>
            </div>
          )}

          <form className={styles["login-form"]} onSubmit={onSubmit}>
            <Input
              label="Admin email"
              type="email"
              name="email"
              autoComplete="email"
              placeholder="Enter your admin email"
              value={email}
              onChange={(event) => setEmail(event.target.value)}
              className={styles["login-input"]}
              labelClassName={styles["login-label"]}
              required
            />
            <Input
              label="Password"
              type={showPassword ? "text" : "password"}
              name="password"
              autoComplete="current-password"
              placeholder="Enter your password"
              value={password}
              onChange={(event) => setPassword(event.target.value)}
              className={styles["login-input"]}
              labelClassName={styles["login-label"]}
              required
              action={
                <button
                  type="button"
                  className={styles["login-eye"]}
                  onClick={() => setShowPassword((value) => !value)}
                  aria-label={showPassword ? "Hide password" : "Show password"}
                  title={showPassword ? "Hide password" : "Show password"}
                >
                  <Icon name={showPassword ? "eye" : "eyeOff"} size={18} />
                </button>
              }
            />

            <p className={styles["login-reset-note"]}>
              <span>Forgot password?</span> Contact your system administrator.
            </p>

            <Button
              type="submit"
              loading={loading}
              disabled={!email || !password}
              className={styles["login-submit"]}
            >
              Sign in
            </Button>
          </form>

          <div className={styles["login-security"]}>
            <Icon name="lock" size={16} />
            <span>Restricted access for BorrowCircle administrators.</span>
          </div>
        </section>

        <footer className={styles["login-footer"]}>
          BorrowCircle Admin · Secure sign-in
        </footer>
      </main>
    </div>
  );
}
