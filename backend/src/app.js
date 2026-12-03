const express = require("express");
const path = require("path");
const cookieParser = require("cookie-parser");
const morgan = require("morgan");
const cors = require("cors");

const userRoutes = require("./routes/user.routes");
const itemRoutes = require("./routes/item.routes");
const borrowRequestRoutes = require("./routes/borrowRequests.routes");
const loanRoutes = require("./routes/loan.routes");
const reviewRoutes = require("./routes/review.routes");
const chatRoutes = require("./routes/chat.routes");
const adminRoutes = require("./routes/admin.routes");
const errorHandler = require("./middlewares/error.middleware");

const app = express();

app.use(morgan(process.env.NODE_ENV === "production" ? "combined" : "dev"));

// The Flutter web admin runs on a random localhost port in dev, so allow any
// localhost origin (dev only). In production, set CORS_ORIGIN to a fixed value.
app.use(
  cors({
    origin: (origin, cb) => {
      if (!origin) return cb(null, true);
      if (process.env.CORS_ORIGIN) return cb(null, origin === process.env.CORS_ORIGIN);
      // dev: allow any localhost / 127.0.0.1 origin
      return cb(null, /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin));
    },
    credentials: true,
  }),
);

app.use(express.json());
app.use(cookieParser());
app.use("/uploads", express.static(path.join(__dirname, "../uploads")));

app.get('/health', (req, res) => {
  res.json({ status: 'ok', timestamp: new Date().toISOString() });
});  

app.use("/api/users", userRoutes);
app.use("/api/items", itemRoutes);
app.use("/api/requests", borrowRequestRoutes);
app.use("/api/loans", loanRoutes);
app.use("/api/reviews", reviewRoutes);
app.use("/api/chats", chatRoutes);
app.use("/api/admin", adminRoutes);

app.use((req, res) => {
  res.status(404).json({ success: false, message: "Route not found" });
});

app.use(errorHandler);

module.exports = app;