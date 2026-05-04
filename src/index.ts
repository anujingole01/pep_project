import express from "express";
import { mkdir } from "fs/promises";
import { join } from "path";
import { rateLimiter } from "./middleware/rateLimiter";
import executeRouter from "./routes/execute";

const app = express();
const PORT = parseInt(process.env.PORT || "3000", 10);
const TMP_DIR = process.env.TMP_DIR || join(process.cwd(), "tmp");

// Serve web playground UI
app.use(express.static(join(process.cwd(), "public")));

// Middleware
app.use(express.json({ limit: "1mb" }));
app.use(rateLimiter);

// Routes
app.use("/", executeRouter);

app.get("/health", (_req, res) => {
  res.json({ status: "ok", timestamp: new Date().toISOString() });
});

// 404 handler
app.use((_req, res) => {
  res.status(404).json({ error: "Not found" });
});

// Start server
async function start() {
  // Ensure tmp directory exists
  await mkdir(TMP_DIR, { recursive: true });
  console.log(`[API] Temp directory: ${TMP_DIR}`);

  app.listen(PORT, "0.0.0.0", () => {
    console.log(`[API] Server running on port ${PORT}`);
    console.log(`[API] POST /execute  — run code in an isolated container`);
    console.log(`[API] GET  /health   — health check`);
  });
}

start().catch((err) => {
  console.error("[API] Failed to start:", err);
  process.exit(1);
});

export default app;
