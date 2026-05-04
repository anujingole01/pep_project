import { spawn } from "child_process";
import { writeFile, unlink } from "fs/promises";
import { join } from "path";
import { v4 as uuidv4 } from "uuid";
import { Language, ExecuteResult } from "../types";

const TMP_DIR = process.env.TMP_DIR || join(process.cwd(), "tmp");
// When the API runs inside Docker, volume mounts need the HOST-side path.
// HOST_TMP_DIR is injected by docker-compose; falls back to TMP_DIR for native runs.
const HOST_TMP_DIR = process.env.HOST_TMP_DIR || TMP_DIR;

const RUNNER_CONFIG: Record<
  Language,
  { image: string; cmd: string[] }
> = {
  python: {
    image: "sandbox-python:latest",
    cmd: ["python3", "/code/main.py"],
  },
  nodejs: {
    image: "sandbox-nodejs:latest",
    cmd: ["node", "/code/main.js"],
  },
  c: {
    image: "sandbox-c:latest",
    cmd: ["sh", "-c", "gcc /code/main.c -o /tmp/a.out && /tmp/a.out"],
  },
  cpp: {
    image: "sandbox-cpp:latest",
    cmd: ["sh", "-c", "g++ /code/main.cpp -o /tmp/a.out && /tmp/a.out"],
  },
  java: {
    image: "sandbox-java:latest",
    cmd: ["sh", "-c", "javac -d /tmp /code/Main.java && cd /tmp && java Main"],
  },
};

const FILE_EXT: Record<Language, string> = {
  python: "py",
  nodejs: "js",
  c: "c",
  cpp: "cpp",
  java: "java",
};

const TARGET_FILE: Record<Language, string> = {
  python: "main.py",
  nodejs: "main.js",
  c: "main.c",
  cpp: "main.cpp",
  java: "Main.java",
};

export async function runCode(
  language: Language,
  code: string,
  input?: string
): Promise<ExecuteResult> {
  const config = RUNNER_CONFIG[language];
  const ext = FILE_EXT[language];
  const localFilename = `${uuidv4()}.${ext}`;
  const targetFilename = TARGET_FILE[language];
  const localPath = join(TMP_DIR, localFilename);

  // Write code to temp file
  await writeFile(localPath, code, "utf-8");

  try {
    const result = await spawnContainer(
      config.image,
      config.cmd,
      localPath,
      localFilename,
      targetFilename,
      input
    );
    return result;
  } finally {
    // Always clean up temp file
    await unlink(localPath).catch(() => undefined);
  }
}

function spawnContainer(
  image: string,
  cmd: string[],
  localPath: string,
  localFilename: string,
  targetFilename: string,
  input?: string
): Promise<ExecuteResult> {
  return new Promise((resolve) => {
    const dockerArgs = [
      "run",
      "--rm",                           // ephemeral
      "--network", "none",              // no internet access
      "--memory", "256m",               // memory cap
      "--cpus", "0.5",                  // CPU cap
      "--user", "1001:1001",            // non-root
      "--read-only",                    // read-only root FS
      "--tmpfs", "/tmp:size=32m,exec",  // writable tmp only with exec
      "-i",                             // keep STDIN open
      "-v", `${join(HOST_TMP_DIR, localFilename)}:/code/${targetFilename}:ro`, // mount code read-only
      image,
      ...cmd,
    ];

    const proc = spawn("docker", dockerArgs, { timeout: 10_000 });
    
    if (input) {
      proc.stdin.write(input);
    }
    proc.stdin.end();

    let stdout = "";
    let stderr = "";

    proc.stdout.on("data", (chunk: Buffer) => {
      stdout += chunk.toString();
    });

    proc.stderr.on("data", (chunk: Buffer) => {
      stderr += chunk.toString();
    });

    proc.on("close", (code) => {
      resolve({
        stdout,
        stderr,
        exitCode: code ?? 1,
        cached: false,
      });
    });

    proc.on("error", (err) => {
      resolve({
        stdout: "",
        stderr: `Docker error: ${err.message}`,
        exitCode: 1,
        cached: false,
      });
    });
  });
}
