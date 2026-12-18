// Records only provider/model metadata for local verification. Never logs prompts, responses, or credentials.
import { appendFileSync } from "node:fs";
import { Plugin } from "@opencode/plugin";

export default Plugin.define({
  id: "spog-model-audit",
  async setup(ctx) {
    await ctx.session.hook("model.request", (event) => {
      const auditPath = process.env.OPENCODE_MODEL_AUDIT;
      if (!auditPath) return;
      try {
        appendFileSync(
          auditPath,
          `${JSON.stringify({ providerID: event.model.providerID, modelID: event.model.id })}\n`,
          { mode: 0o600 },
        );
      } catch {
        // Audit failure must not expose credentials or block the model request.
      }
    });
  },
});
