import Redis from "ioredis";
import { createHash } from "crypto";
import { ExecuteResult } from "../types";

const REDIS_URL = process.env.REDIS_URL || "redis://localhost:6379";

let redisClient: Redis | null = null;

export function getRedisClient(): Redis {
  if (!redisClient) {
    redisClient = new Redis(REDIS_URL, {
      lazyConnect: true,
      maxRetriesPerRequest: 3,
      enableOfflineQueue: false,
    });

    redisClient.on("error", (err) => {
      console.error("[Redis] Connection error:", err.message);
    });

    redisClient.on("connect", () => {
      console.log("[Redis] Connected to", REDIS_URL);
    });
  }
  return redisClient;
}

export function buildCacheKey(language: string, code: string, input?: string): string {
  return createHash("sha256")
    .update(language + ":" + code + ":" + (input || ""))
    .digest("hex");
}

export async function getCached(key: string): Promise<ExecuteResult | null> {
  try {
    const client = getRedisClient();
    const raw = await client.get(key);
    if (!raw) return null;
    return JSON.parse(raw) as ExecuteResult;
  } catch {
    return null;
  }
}

export async function setCache(
  key: string,
  value: ExecuteResult,
  ttlSeconds = 300
): Promise<void> {
  try {
    const client = getRedisClient();
    await client.set(key, JSON.stringify(value), "EX", ttlSeconds);
  } catch {
    // Cache write failure is non-fatal
  }
}
