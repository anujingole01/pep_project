import { Router, Request, Response } from "express";
import { ExecuteRequest, ExecuteResult } from "../types";
import { runCode } from "../services/runner";
import { buildCacheKey, getCached, setCache } from "../services/cache";

const router = Router();

router.post("/execute", async (req: Request, res: Response): Promise<void> => {
  const { language, code, input } = req.body as Partial<ExecuteRequest>;

  // Validate input
  if (!language || !["python", "nodejs", "c", "cpp", "java"].includes(language)) {
    res.status(400).json({
      error: "Invalid language",
      message: 'language must be "python", "nodejs", "c", "cpp", or "java"',
    });
    return;
  }

  if (!code || typeof code !== "string" || code.trim().length === 0) {
    res.status(400).json({
      error: "Invalid code",
      message: "code must be a non-empty string",
    });
    return;
  }

  if (code.length > 50_000) {
    res.status(400).json({
      error: "Code too large",
      message: "code must be under 50,000 characters",
    });
    return;
  }

  // Check cache
  const cacheKey = buildCacheKey(language, code, input);
  const cached = await getCached(cacheKey);
  if (cached) {
    res.json({ ...cached, cached: true });
    return;
  }

  // Run in container
  let result: ExecuteResult;
  try {
    result = await runCode(language, code, input);
  } catch (err) {
    res.status(500).json({
      error: "Execution failed",
      message: err instanceof Error ? err.message : "Unknown error",
    });
    return;
  }

  // Store in cache (TTL 5 minutes)
  await setCache(cacheKey, result, 300);

  res.json(result);
});

export default router;
