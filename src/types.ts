export type Language = "python" | "nodejs" | "c" | "cpp" | "java";

export interface ExecuteRequest {
  language: Language;
  code: string;
  input?: string;
}

export interface ExecuteResult {
  stdout: string;
  stderr: string;
  exitCode: number;
  cached: boolean;
}
