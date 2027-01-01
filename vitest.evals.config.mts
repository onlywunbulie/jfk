import { fileURLToPath } from "node:url";
import { defineConfig } from "vitest/config";

const src = fileURLToPath(new URL("./src", import.meta.url));

/** The agent evals. They call a real model, so they're slow, use your Claude plan and stay out of CI. */
export default defineConfig({
  test: {
    environment: "node",
    include: ["evals/**/*.eval.ts"],
    setupFiles: ["./src/test/setup.ts"],
    testTimeout: 300_000,
    hookTimeout: 60_000,
  },
  resolve: {
    alias: { "@": src, "server-only": `${src}/test/server-only-stub.ts` },
  },
});
