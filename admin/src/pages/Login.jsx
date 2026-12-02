import { useState } from "react";
import { Navigate, useLocation } from "react-router-dom";
import useAuth from "../hooks/useAuth";
import Button from "../components/ui/Button";
import Input from "../components/ui/Input";
import Icon from "../components/ui/icons";
import { errorMessage } from "../api/axios";
import styles from "./pages.module.css";

export default function Login() {
  const { user, isAdmin, login, logout } = useAuth();
  const location = useLocation();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [showPassword, setShowPassword] = useState(false);
  const [error, setError] = useState(null);
  const [loading, setLoading] = useState(false);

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
        {/* Left: branding pane with the campus photo */}
        <section className={styles["login-branding"]}>
          <div className={styles["login-badge"]}>
            <span className={styles["login-badge-dot"]} aria-hidden="true" />
            BorrowCircle · Campus Marketplace
          </div>

          <div className={styles["login-hero"]}>
            <div className={styles["login-image-frame"]}>
              <img
                src="/login-campus.jpg"
                alt="Students sharing books at a campus table"
              />
            </div>
            <h1 className={styles["login-hero-title"]}>Borrow. Lend. Connect.</h1>
            <p className={styles["login-hero-text"]}>
              The student marketplace for sharing what you own with the people
              around you.
            </p>
          </div>

          <div className={styles["login-dots"]} aria-hidden="true">
            <span className={styles["login-dot-active"]} />
            <span className={styles["login-dot"]} />
            <span className={styles["login-dot"]} />
          </div>
        </section>

        {/* Right: the sign-in form */}
        <section className={styles["login-panel"]}>
          <header className={styles["login-panel-head"]}>
            <img
              src="/borrowcircle-logo.jpeg"
              alt=""
              className={styles["login-logo"]}
            />
            <div>
              <div className={styles["login-title"]}>BorrowCircle</div>
              <div className={styles["login-subtitle"]}>
                Administrator portal
              </div>
            </div>
          </header>

          <div className={styles["login-form-wrap"]}>
            <div className={styles["login-form-head"]}>
              <h2 className={styles["login-form-title"]}>Welcome back</h2>
              <p className={styles["login-form-text"]}>
                Sign in with your administrator account to continue.
              </p>
            </div>

            {error && (
              <div className={styles["login-error"]} role="alert">
                <Icon name="alert" size={16} />
                <span>{error}</span>
              </div>
            )}

            <form className={styles["login-form"]} onSubmit={onSubmit}>
              <Input
                label="Email"
                type="email"
                name="email"
                autoComplete="email"
                placeholder="admin@college.edu"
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
                placeholder="••••••••"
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

              <Button
                type="submit"
                loading={loading}
                disabled={!email || !password}
                className={styles["login-submit"]}
              >
                Sign in
              </Button>
            </form>
          </div>

          <p className={styles["login-footer"]}>
            Restricted area · BorrowCircle v1.0
          </p>
        </section>
      </main>
    </div>
  );
}
