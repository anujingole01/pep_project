import { RequestHandler } from "express";
import { getRedisClient } from "../services/cache";

const WINDOW_SECONDS = 60;
const MAX_REQUESTS = 10;

export const rateLimiter: RequestHandler = async (req, res, next) => {
  const ip = req.ip ?? "unknown";
  const key = `rate:${ip}`;

  try {
    const client = getRedisClient();
    const pipeline = client.pipeline();
    pipeline.incr(key);
    pipeline.expire(key, WINDOW_SECONDS);
    const results = await pipeline.exec();

    const count = results?.[0]?.[1] as number | undefined;

    if (count !== undefined && count > MAX_REQUESTS) {
      res.status(429).json({
        error: "Too many requests",
        message: `Rate limit: ${MAX_REQUESTS} requests per ${WINDOW_SECONDS}s`,
        retryAfter: WINDOW_SECONDS,
      });
      return;
    }
  } catch {
    // If Redis is down, allow the request through
  }

  next();
};
