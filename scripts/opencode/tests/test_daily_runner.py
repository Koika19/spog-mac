from __future__ import annotations

import json
import os
import ssl
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from urllib.error import HTTPError

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import daily_runner as dr


def completed(stdout: str = "", stderr: str = "", code: int = 0) -> subprocess.CompletedProcess[str]:
    return subprocess.CompletedProcess(args=["fake"], returncode=code, stdout=stdout, stderr=stderr)


def text_stdout(text: str) -> str:
    return json.dumps({"type": "text", "part": {"text": text}}) + "\n"


def write_audit(path: Path, choice: dr.ModelChoice) -> None:
    provider = dr.PROVIDER_PREFIX[choice.provider]
    model_id = choice.model.split("/", 1)[1]
    path.write_text(json.dumps({"providerID": provider, "modelID": model_id}) + "\n", encoding="utf-8")


class FakeClient:
    def __init__(self, models: dict[str, list[str]], auth: dict[str, bool], handler=None) -> None:
        self.models = models
        self.auth = auth
        self.handler = handler
        self.copilot_cli: str | None = "/fake/copilot"
        self.calls: list[tuple[str, dr.ModelChoice, str]] = []

    def list_models(self) -> dict[str, list[str]]:
        return self.models

    def auth_flags(self) -> dict[str, bool]:
        return self.auth

    def run_agent(
        self,
        role: str,
        choice: dr.ModelChoice,
        context_path: Path,
        audit_path: Path,
        env_extra: dict[str, str],
        timeout: int = 600,
    ) -> subprocess.CompletedProcess[str]:
        self.calls.append((role, choice, context_path.read_text(encoding="utf-8")))
        if self.handler is None:
            write_audit(audit_path, choice)
            return completed(stdout=text_stdout("ok"))
        return self.handler(role, choice, context_path, audit_path, env_extra, timeout)


ALL_AUTH = {"opencode": True, "openrouter": True, "gemini": True, "zai": True, "siliconflow": True, "gigachat": True, "github-copilot": True}
BASE_MODELS = {
    "opencode": ["opencode/deepseek-v4.1-flash-free", "opencode/mimo-v2.6-flash-free"],
    "gigachat": ["gigachat/GigaChat-2", "gigachat/GigaChat-2-Lite"],
    "github-copilot": ["github-copilot/gpt-5.4-nano"],
}
COHERE_MODELS = {
    **BASE_MODELS,
    "cohere": [
        "cohere/command-a-reasoning-08-2025",
        "cohere/command-a-plus-05-2026",
        "cohere/command-a-03-2025",
        "cohere/north-mini-code-1.0",
    ],
    "cloudflare-workers-ai": [
        "cloudflare-workers-ai/@cf/openai/gpt-oss-120b",
        "cloudflare-workers-ai/@cf/deepseek-ai/deepseek-v4.1-flash-1214",
    ],
}
COHERE_AUTH = {**ALL_AUTH, "cohere": True}
GEMINI_MODELS = {
    **BASE_MODELS,
    "google": ["google/gemini-3.6-flash", "google/gemini-3.5-flash-lite"],
}
ZAI_MODELS = {
    **BASE_MODELS,
    "zai": [
        "zai/glm-4.7-flash",
        "zai/glm-4.5-flash",
        "zai/glm-4.6v-flash",
        "zai/glm-5.3-flash",
        "zai/glm-5.4",
    ],
}
SILICONFLOW_MODELS = {
    **BASE_MODELS,
    "siliconflow": [
        "siliconflow/openai/gpt-120b",
        "siliconflow/openai/gpt-oss-120b",
        "siliconflow/deepseek-ai/DeepSeek-V4-Flash",
        "siliconflow/Qwen/Qwen3-Coder-30B-A3B-Instruct",
        "siliconflow/deepseek-ai/DeepSeek-V4-Pro",
        "siliconflow/moonshotai/Kimi-K3",
    ],
}
BASE_HANDLER = lambda *args: (write_audit(args[3], args[1]) or completed(stdout=text_stdout("ok")))


class BaseCase(unittest.TestCase):
    def setUp(self) -> None:
        patcher = patch.dict(os.environ, {"SPOG_GIGACHAT_STOP_NOTICE": "1"}, clear=False)
        patcher.start()
        self.addCleanup(patcher.stop)
        for name in (
            "OPENROUTER_API_KEY",
            "GIGACHAT_AUTH_KEY",
            "SPOG_GEMINI_FREE_CONFIRMED",
            "SPOG_GEMINI_DAILY_REQUESTS",
            "SPOG_OPENCODE_ENABLED",
            "SPOG_OPENROUTER_ENABLED",
            "SPOG_GEMINI_ENABLED",
            "SPOG_GIGACHAT_ENABLED",
            "SPOG_COPILOT_ENABLED",
            "SPOG_GIGACHAT_STOP_NOTICE",
            "SPOG_GIGACHAT_NOTICE_MODEL",
            "SPOG_MAX_TASK_FAILURES",
            "SPOG_COORDINATOR_MODEL",
            "SPOG_RESEARCHER_MODEL",
            "SPOG_DEVELOPER_MODEL",
            "SPOG_REVIEWER_MODEL",
            "SPOG_NOTIFIER_MODEL",
            "SPOG_COHERE_ENABLED",
            "SPOG_COHERE_DAILY_REQUESTS",
            "SPOG_CLOUDFLARE_ENABLED",
            "SPOG_CLOUDFLARE_FREE_CONFIRMED",
            "SPOG_CLOUDFLARE_DAILY_REQUESTS",
            "SPOG_ZAI_ENABLED",
            "SPOG_ZAI_FREE_CONFIRMED",
            "SPOG_ZAI_DAILY_REQUESTS",
            "SPOG_SILICONFLOW_ENABLED",
            "SPOG_SILICONFLOW_CONFIRMED",
            "SPOG_SILICONFLOW_DAILY_REQUESTS",
            "SILICONFLOW_API_KEY",
            "ZAI_API_KEY",
            "CLOUDFLARE_ACCOUNT_ID",
            "CLOUDFLARE_API_KEY",
            "CLOUDFLARE_WORKERS_AI_TOKEN",
            "CLOUDFLARE_API_TOKEN",
        ):
            os.environ.pop(name, None)
        os.environ["SPOG_GIGACHAT_STOP_NOTICE"] = "1"
        reachable = patch.object(dr, "gigachat_reachable", return_value=True)
        reachable.start()
        self.addCleanup(reachable.stop)
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.dir = Path(self.tmp.name)

    def ledger(self, name: str = "ledger.json") -> dr.Ledger:
        return dr.Ledger(self.dir / name)

    def logger(self) -> dr.Logger:
        return dr.Logger(self.dir / "runner.log")

    def registry(self, client: FakeClient, ledger: dr.Ledger) -> dr.ProviderRegistry:
        with patch.object(dr, "preflight_openrouter", side_effect=dr.ProviderBlocked("test OpenRouter skip")):
            registry = dr.ProviderRegistry(client, ledger)
            registry.preflight()
        return registry


class ProviderEnvTests(unittest.TestCase):
    def test_private_provider_env_loads_known_values_and_maps_gemini_key(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "providers.env"
            path.write_text(
                "COHERE_API_KEY='test cohere secret'\n"
                "GEMINI_API_KEY='test-gemini-secret'\n"
                "CLOUDFLARE_ACCOUNT_ID='test-account'\n"
                "SPOG_GEMINI_FREE_CONFIRMED='true'\n"
                "SPOG_ZAI_FREE_CONFIRMED='true'\n"
                "SPOG_ZAI_DAILY_REQUESTS='25'\n"
                "SPOG_COORDINATOR_MODEL='opencode/deepseek-v4.1-flash-free'\n"
                "SPOG_RESEARCHER_MODEL='opencode/mimo-v2.6-flash-free'\n"
                "GIGACHAT_API_URL='https://legacy.invalid/api/v1/'\n",
                encoding="utf-8",
            )
            path.chmod(0o600)
            with patch.dict(os.environ, {"SPOG_PROVIDER_ENV_FILE": str(path)}, clear=False):
                for name in ("COHERE_API_KEY", "GEMINI_API_KEY", "GOOGLE_GENERATIVE_AI_API_KEY", "CLOUDFLARE_ACCOUNT_ID", "SPOG_GEMINI_FREE_CONFIRMED", "SPOG_ZAI_FREE_CONFIRMED", "SPOG_ZAI_DAILY_REQUESTS", "SPOG_COORDINATOR_MODEL", "SPOG_RESEARCHER_MODEL", "GIGACHAT_API_URL"):
                    os.environ.pop(name, None)
                self.assertEqual(dr.load_provider_env(), path)
                self.assertEqual(os.environ["COHERE_API_KEY"], "test cohere secret")
                self.assertEqual(os.environ["GOOGLE_GENERATIVE_AI_API_KEY"], "test-gemini-secret")
                self.assertEqual(os.environ["CLOUDFLARE_ACCOUNT_ID"], "test-account")
                self.assertEqual(os.environ["SPOG_GEMINI_FREE_CONFIRMED"], "true")
                self.assertEqual(os.environ["SPOG_ZAI_FREE_CONFIRMED"], "true")
                self.assertEqual(os.environ["SPOG_ZAI_DAILY_REQUESTS"], "25")
                self.assertEqual(os.environ["SPOG_COORDINATOR_MODEL"], "opencode/deepseek-v4.1-flash-free")
                self.assertEqual(os.environ["SPOG_RESEARCHER_MODEL"], "opencode/mimo-v2.6-flash-free")
                self.assertEqual(os.environ["GIGACHAT_API_URL"], "https://legacy.invalid/api/v1/")

    def test_gigachat_endpoint_override_and_plugin_ca_reachability(self) -> None:
        with patch.dict(os.environ, {}, clear=False):
            os.environ.pop("GIGACHAT_API_URL", None)
            self.assertEqual(dr.gigachat_api_url(), "https://api.giga.chat/v1")
            os.environ["GIGACHAT_API_URL"] = "https://gigachat.devices.sberbank.ru/api/v1/"
            self.assertEqual(dr.gigachat_api_url(), "https://gigachat.devices.sberbank.ru/api/v1")
            seen: dict[str, object] = {}

            class Response:
                status = 404

                def __enter__(self):
                    return self

                def __exit__(self, *args):
                    return False

            def fake_urlopen(request, timeout, context):
                seen["url"] = request.full_url
                seen["timeout"] = timeout
                seen["context"] = context
                return Response()

            with patch.object(dr.urllib.request, "urlopen", side_effect=fake_urlopen):
                self.assertTrue(dr.gigachat_reachable(timeout=0.5))
            self.assertEqual(seen["url"], "https://gigachat.devices.sberbank.ru/api/v1/models")
            self.assertEqual(seen["timeout"], 0.5)
            self.assertIsInstance(seen["context"], ssl.SSLContext)

    def test_existing_process_environment_takes_precedence(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "providers.env"
            path.write_text("COHERE_API_KEY='file-value'\n", encoding="utf-8")
            path.chmod(0o600)
            with patch.dict(os.environ, {"SPOG_PROVIDER_ENV_FILE": str(path), "COHERE_API_KEY": "process-value"}, clear=False):
                dr.load_provider_env()
                self.assertEqual(os.environ["COHERE_API_KEY"], "process-value")

    def test_rejects_unsupported_entries_without_echoing_values(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "providers.env"
            path.write_text("UNEXPECTED_KEY='never-print-this-secret'\n", encoding="utf-8")
            path.chmod(0o600)
            with patch.dict(os.environ, {"SPOG_PROVIDER_ENV_FILE": str(path)}, clear=False):
                with self.assertRaises(dr.RunnerError) as raised:
                    dr.load_provider_env()
                self.assertNotIn("never-print-this-secret", str(raised.exception))

    def test_auth_flags_accept_environment_credentials(self) -> None:
        client = dr.OpenCodeClient("opencode", Path.cwd())
        with patch.dict(
            os.environ,
            {
                "COHERE_API_KEY": "cohere-test",
                "GEMINI_API_KEY": "gemini-test",
                "GIGACHAT_CREDENTIALS": "gigachat-test",
                "ZAI_API_KEY": "zai-test",
            },
            clear=False,
        ), patch.object(dr, "run_command", return_value=completed(stdout="")):
            flags = client.auth_flags()
        self.assertTrue(flags["cohere"])
        self.assertTrue(flags["gemini"])
        self.assertTrue(flags["gigachat"])
        self.assertTrue(flags["zai"])


class LedgerTests(BaseCase):
    def test_ledger_exhaustion_persists_same_day_and_resets_next_day(self) -> None:
        path = self.dir / "ledger.json"
        with patch.object(dr, "local_date", return_value="2026-12-17"):
            ledger = dr.Ledger(path)
            ledger.mark_exhausted("opencode", "quota")
            ledger.record_request("opencode")
            self.assertTrue(dr.Ledger(path).exhausted("opencode"))
            self.assertEqual((path.stat().st_mode & 0o777), 0o600)
        with patch.object(dr, "local_date", return_value="2026-12-18"):
            fresh = dr.Ledger(path)
            self.assertFalse(fresh.exhausted("opencode"))
            self.assertEqual(fresh.provider("opencode")["requests"], 0)


class OpenRouterTests(BaseCase):
    def test_eligible_models_require_free_zero_price_text_and_tools(self) -> None:
        def model(model_id, prompt="0", completion="0", tools=True):
            return {
                "id": model_id,
                "pricing": {"prompt": prompt, "completion": completion},
                "architecture": {"input_modalities": ["text"], "output_modalities": ["text"]},
                "supported_parameters": ["tools"] if tools else [],
            }

        catalog = {"data": [
            model("vendor/free-model:free"),
            model("vendor/paid:free", prompt="0.000001"),
            model("vendor/not-free"),
            model("vendor/no-tools:free", tools=False),
        ]}
        self.assertEqual(dr.openrouter_eligible_models(catalog), ["vendor/free-model:free"])
        self.assertEqual(
            dr.openrouter_order(dr.openrouter_eligible_models(catalog)),
            ["vendor/free-model:free"],
        )

    def test_openrouter_preferred_order_is_preserved_and_avoids_gemma_first(self) -> None:
        models = [
            "google/gemma-4-31b-it:free",
            "z-ai/glm-5.3:free",
            "vendor/other:free",
            "nvidia/nemotron-3.5-lightning:free",
            "deepseek/deepseek-free:free",
        ]
        self.assertEqual(
            dr.openrouter_order(models),
            [
                "deepseek/deepseek-free:free",
                "nvidia/nemotron-3.5-lightning:free",
                "z-ai/glm-5.3:free",
                "google/gemma-4-31b-it:free",
                "vendor/other:free",
            ],
        )

    def test_openrouter_403_and_zero_quota_fail_closed_without_leaking_key(self) -> None:
        os.environ["OPENROUTER_API_KEY"] = "test-placeholder-key"
        error = HTTPError(dr.OPENROUTER_KEY_URL, 403, "Forbidden", {}, None)
        with patch.object(dr, "http_json", side_effect=error):
            with self.assertRaises(dr.ProviderBlocked) as ctx:
                dr.preflight_openrouter()
        self.assertIn("403", str(ctx.exception))
        self.assertNotIn("test-placeholder-key", str(ctx.exception))

        with patch.object(
            dr,
            "http_json",
            return_value={"data": {"is_free_tier": True, "free_model_daily_requests": {"remaining": 0}}},
        ):
            with self.assertRaises(dr.ProviderBlocked):
                dr.preflight_openrouter()

    def test_openrouter_requires_env_key(self) -> None:
        with self.assertRaises(dr.ProviderBlocked):
            dr.preflight_openrouter()

    def test_openrouter_live_catalog_returns_prefixed_models(self) -> None:
        os.environ["OPENROUTER_API_KEY"] = "test-placeholder-key"
        key_data = {"data": {"is_free_tier": True, "free_model_daily_requests": {"remaining": 5}}}
        catalog = {"data": [{
            "id": "vendor/free-model:free",
            "pricing": {"prompt": "0", "completion": "0"},
            "architecture": {"input_modalities": ["text"], "output_modalities": ["text"]},
            "supported_parameters": ["tools"],
        }]}
        with patch.object(dr, "http_json", side_effect=[key_data, catalog]):
            self.assertEqual(dr.preflight_openrouter(), ["openrouter/vendor/free-model:free"])


class RegistryTests(BaseCase):
    def test_daily_and_long_term_provider_rules(self) -> None:
        client = FakeClient(BASE_MODELS, ALL_AUTH, BASE_HANDLER)
        ledger = self.ledger()
        registry = self.registry(client, ledger)
        self.assertTrue(registry.infos["opencode"].enabled)
        self.assertTrue(registry.infos["gigachat"].enabled)
        self.assertTrue(registry.infos["github-copilot"].enabled)
        self.assertFalse(registry.infos["openrouter"].enabled)
        self.assertFalse(registry.infos["gemini"].enabled)
        self.assertEqual(registry.daily_choices(""), [dr.ModelChoice("opencode", "opencode/deepseek-v4.1-flash-free")])

        dev = dr.ModelChoice("opencode", "opencode/deepseek-v4.1-flash-free")
        with self.assertRaises(dr.ProviderBlocked):
            registry.verify_before_call(dr.ModelChoice("gigachat", "gigachat/GigaChat-2"), daily_success=False)
        with self.assertRaises(dr.ProviderBlocked):
            registry.reviewer_choices(dev, daily_success=False)
        reviewers = registry.reviewer_choices(dev, daily_success=True)
        self.assertTrue(reviewers)
        for choice in reviewers:
            self.assertNotEqual(choice.provider, dev.provider)
            self.assertNotEqual(choice.model, dev.model)

    def test_all_provider_enable_flags_skip_preflight_and_work(self) -> None:
        cases = (
            ("SPOG_OPENCODE_ENABLED", "opencode"),
            ("SPOG_COHERE_ENABLED", "cohere"),
            ("SPOG_OPENROUTER_ENABLED", "openrouter"),
            ("SPOG_GEMINI_ENABLED", "gemini"),
            ("SPOG_CLOUDFLARE_ENABLED", "cloudflare"),
            ("SPOG_ZAI_ENABLED", "zai"),
            ("SPOG_GIGACHAT_ENABLED", "gigachat"),
            ("SPOG_COPILOT_ENABLED", "github-copilot"),
        )
        for flag, provider in cases:
            with self.subTest(flag=flag):
                with patch.dict(os.environ, {flag: "false"}):
                    client = FakeClient(COHERE_MODELS, COHERE_AUTH, BASE_HANDLER)
                    registry = self.registry(client, self.ledger(f"{provider}.json"))
                    info = registry.infos[provider]
                    self.assertFalse(info.enabled)
                    self.assertIn(flag, info.reason)
                    self.assertNotIn(provider, [item.provider for item in registry.daily_choices("")])
                    self.assertIsNone(registry._usable(provider))

    def test_exhausted_daily_leaves_no_daily_work_even_with_long_term_available(self) -> None:
        client = FakeClient(BASE_MODELS, ALL_AUTH, BASE_HANDLER)
        ledger = self.ledger()
        registry = self.registry(client, ledger)
        ledger.mark_exhausted("opencode", "quota/429")
        self.assertFalse(registry.has_daily(""))
        self.assertEqual(registry.daily_choices(""), [])
        self.assertTrue(registry.infos["gigachat"].enabled)
        self.assertTrue(registry.infos["github-copilot"].enabled)
        with self.assertRaises(dr.ProviderBlocked):
            registry.verify_before_call(dr.ModelChoice("gigachat", "gigachat/GigaChat-2"), daily_success=False)

    def test_stop_notice_uses_cheapest_listed_gigachat_model(self) -> None:
        registry = self.registry(FakeClient(BASE_MODELS, ALL_AUTH, BASE_HANDLER), self.ledger())
        self.assertEqual(registry.stop_notice_choice(), dr.ModelChoice("gigachat", "gigachat/GigaChat-2-Lite"))


class ProviderExtensionTests(BaseCase):
    def test_cloudflare_excludes_models_that_require_paid_billing(self) -> None:
        models = [
            "cloudflare-workers-ai/@cf/openai/gpt-oss-120b",
            "cloudflare-workers-ai/@cf/deepseek-ai/deepseek-v4.1-flash-1214",
            "cloudflare-workers-ai/@cf/zai-org/glm-5.3",
        ]
        self.assertEqual(
            dr.cloudflare_order(models),
            ["cloudflare-workers-ai/@cf/openai/gpt-oss-120b"],
        )

    def test_cohere_is_daily_and_independent_reviewer_after_opencode(self) -> None:
        client = FakeClient(COHERE_MODELS, COHERE_AUTH, BASE_HANDLER)
        ledger = self.ledger()
        registry = self.registry(client, ledger)
        info = registry.infos["cohere"]
        self.assertTrue(info.enabled)
        self.assertEqual(info.models[0], "cohere/command-a-reasoning-08-2025")
        self.assertEqual(
            registry.daily_choices(""),
            [
                dr.ModelChoice("opencode", "opencode/deepseek-v4.1-flash-free"),
                dr.ModelChoice("cohere", "cohere/command-a-reasoning-08-2025"),
            ],
        )
        dev = dr.ModelChoice("opencode", "opencode/deepseek-v4.1-flash-free")
        ordered = registry.reviewer_choices(dev, daily_success=True)
        self.assertEqual(ordered[0].provider, "cohere")
        self.assertTrue(all(item.provider != dev.provider and item.model != dev.model for item in ordered))

    def test_cohere_is_skipped_without_stored_auth(self) -> None:
        client = FakeClient(COHERE_MODELS, ALL_AUTH, BASE_HANDLER)
        registry = self.registry(client, self.ledger())
        self.assertFalse(registry.infos["cohere"].enabled)
        self.assertIn("not stored", registry.infos["cohere"].reason)

    def test_cohere_local_daily_cap_marks_exhausted(self) -> None:
        with patch.dict(os.environ, {"SPOG_COHERE_DAILY_REQUESTS": "1"}):
            client = FakeClient(COHERE_MODELS, COHERE_AUTH, BASE_HANDLER)
            ledger = self.ledger()
            registry = self.registry(client, ledger)
            choice = dr.ModelChoice("cohere", "cohere/command-a-reasoning-08-2025")
            registry.verify_before_call(choice, daily_success=True)
            with self.assertRaises(dr.ProviderBlocked):
                registry.verify_before_call(choice, daily_success=True)
            self.assertTrue(ledger.exhausted("cohere"))
            self.assertNotIn("cohere", [item.provider for item in registry.daily_choices("")])

    def test_cloudflare_requires_confirmation_env_and_model_listing(self) -> None:
        client = FakeClient(COHERE_MODELS, COHERE_AUTH, BASE_HANDLER)
        registry = self.registry(client, self.ledger("ledger1.json"))
        self.assertFalse(registry.infos["cloudflare"].enabled)
        self.assertIn("SPOG_CLOUDFLARE_FREE_CONFIRMED", registry.infos["cloudflare"].reason)

        with patch.dict(os.environ, {"SPOG_CLOUDFLARE_FREE_CONFIRMED": "true"}):
            registry = self.registry(FakeClient(COHERE_MODELS, COHERE_AUTH, BASE_HANDLER), self.ledger("ledger2.json"))
            self.assertFalse(registry.infos["cloudflare"].enabled)
            self.assertIn("CLOUDFLARE_ACCOUNT_ID", registry.infos["cloudflare"].reason)

        with patch.dict(
            os.environ,
            {
                "SPOG_CLOUDFLARE_FREE_CONFIRMED": "true",
                "CLOUDFLARE_ACCOUNT_ID": "account-placeholder",
                "CLOUDFLARE_API_KEY": "key-placeholder",
            },
        ):
            registry = self.registry(FakeClient(COHERE_MODELS, COHERE_AUTH, BASE_HANDLER), self.ledger("ledger3.json"))
            info = registry.infos["cloudflare"]
            self.assertTrue(info.enabled)
            self.assertEqual(info.models[0], "cloudflare-workers-ai/@cf/openai/gpt-oss-120b")
            self.assertIn("cloudflare", [item.provider for item in registry.daily_choices("")])
            env = dr.OpenCodeClient.env()
            self.assertEqual(env.get("CLOUDFLARE_ACCOUNT_ID"), "account-placeholder")
            self.assertEqual(env.get("CLOUDFLARE_API_KEY"), "key-placeholder")
            self.assertIsNone(dr.OpenCodeClient.env().get("CLOUDFLARE_API_TOKEN"))
            self.assertIsNone(dr.OpenCodeClient.env().get("CLOUDFLARE_WORKERS_AI_TOKEN"))
            with patch.dict(os.environ, {"AWS_SECRET_ACCESS_KEY": "must-not-forward"}):
                self.assertNotIn("AWS_SECRET_ACCESS_KEY", dr.OpenCodeClient.env())

    def test_cloudflare_local_daily_cap_marks_exhausted(self) -> None:
        with patch.dict(
            os.environ,
            {
                "SPOG_CLOUDFLARE_FREE_CONFIRMED": "true",
                "CLOUDFLARE_ACCOUNT_ID": "account-placeholder",
                "CLOUDFLARE_API_KEY": "key-placeholder",
                "SPOG_CLOUDFLARE_DAILY_REQUESTS": "1",
            },
        ):
            client = FakeClient(COHERE_MODELS, COHERE_AUTH, BASE_HANDLER)
            ledger = self.ledger()
            registry = self.registry(client, ledger)
            choice = dr.ModelChoice("cloudflare", "cloudflare-workers-ai/@cf/openai/gpt-oss-120b")
            registry.verify_before_call(choice, daily_success=True)
            with self.assertRaises(dr.ProviderBlocked):
                registry.verify_before_call(choice, daily_success=True)
            self.assertTrue(ledger.exhausted("cloudflare"))

    def test_unreachable_gigachat_is_skipped_without_long_hang(self) -> None:
        with patch.object(dr, "gigachat_reachable", return_value=False):
            client = FakeClient(COHERE_MODELS, COHERE_AUTH, BASE_HANDLER)
            registry = self.registry(client, self.ledger())
        self.assertFalse(registry.infos["gigachat"].enabled)
        self.assertIn("unreachable", registry.infos["gigachat"].reason)
        self.assertIsNone(registry.stop_notice_choice())

    def test_title_from_plan_handles_markdown_and_generic_headings(self) -> None:
        self.assertEqual(dr.title_from_plan("**Selected task**\n\nCreate docs/DRY_RUN_CHECK.md only", "fallback"), "Create docs/DRY_RUN_CHECK.md only")
        self.assertEqual(dr.title_from_plan("**Create docs/DRY_RUN_CHECK.md**\nplan", "fallback"), "Create docs/DRY_RUN_CHECK.md")
        self.assertEqual(dr.title_from_plan("TASK: Add bounded check\nplan", "fallback"), "Add bounded check")
        self.assertEqual(dr.title_from_plan("NO_TASK\n", "fallback"), "fallback")

    def test_extract_verdicts_tolerates_markdown_and_rejects_multiple(self) -> None:
        self.assertEqual(dr.extract_verdicts("**VERDICT: APPROVE**\n- ok"), ["APPROVE"])
        self.assertEqual(dr.extract_verdicts("- `verdict: fixes.`\n- issue"), ["FIXES"])
        self.assertEqual(dr.extract_verdicts("Findings\nVERDICT: REJECT."), ["REJECT"])
        self.assertEqual(dr.extract_verdicts("VERDICT: APPROVE\nVERDICT: REJECT"), ["APPROVE", "REJECT"])
        self.assertEqual(dr.extract_verdicts("VERDICT: APPROVE please"), [])

    def test_opencode_client_uses_standalone_for_models_and_auth(self) -> None:
        script = self.dir / "fake-opencode"
        script.write_text(
            "#!/usr/bin/env python3\n"
            "import sys\n"
            "if 'models' in sys.argv:\n"
            "    print('cohere/command-a-plus-05-2026')\n"
            "    print('cloudflare-workers-ai/@cf/openai/gpt-oss-120b')\n"
            "else:\n"
            "    print('Cohere Cohere stored')\n"
            "    print('GigaChat (Sberbank) GigaChat (Sberbank) stored')\n",
            encoding="utf-8",
        )
        os.chmod(script, 0o755)
        client = dr.OpenCodeClient(str(script), self.dir, copilot_cli=None)
        models = client.list_models()
        self.assertEqual(models["cohere"], ["cohere/command-a-plus-05-2026"])
        self.assertEqual(models["cloudflare-workers-ai"], ["cloudflare-workers-ai/@cf/openai/gpt-oss-120b"])
        flags = client.auth_flags()
        self.assertTrue(flags["cohere"])
        self.assertTrue(flags["gigachat"])


class ZaiProviderTests(BaseCase):
    def test_zai_requires_confirmation_auth_and_free_allowlist(self) -> None:
        client = FakeClient(ZAI_MODELS, ALL_AUTH, BASE_HANDLER)
        registry = self.registry(client, self.ledger("l1.json"))
        self.assertFalse(registry.infos["zai"].enabled)
        self.assertIn("SPOG_ZAI_FREE_CONFIRMED", registry.infos["zai"].reason)

        with patch.dict(os.environ, {"SPOG_ZAI_FREE_CONFIRMED": "true"}):
            client = FakeClient(ZAI_MODELS, {**ALL_AUTH, "zai": False}, BASE_HANDLER)
            registry = self.registry(client, self.ledger("l2.json"))
            self.assertFalse(registry.infos["zai"].enabled)
            self.assertIn("Z.AI auth", registry.infos["zai"].reason)

        with patch.dict(os.environ, {"SPOG_ZAI_FREE_CONFIRMED": "true"}):
            client = FakeClient(ZAI_MODELS, ALL_AUTH, BASE_HANDLER)
            registry = self.registry(client, self.ledger("l3.json"))
            info = registry.infos["zai"]
            self.assertTrue(info.enabled)
            self.assertEqual(info.kind, "daily")
            self.assertEqual(info.models, ["zai/glm-4.7-flash", "zai/glm-4.5-flash"])
            self.assertNotIn("zai/glm-5.3-flash", info.models)
            self.assertNotIn("zai/glm-5.4", info.models)
            self.assertNotIn("zai/glm-4.6v-flash", info.models)
            self.assertIn("zai", [item.provider for item in registry.daily_choices("")])
            self.assertEqual(
                registry.coordinator_choices("zai/glm-4.5-flash")[0],
                dr.ModelChoice("zai", "zai/glm-4.5-flash"),
            )

    def test_zai_local_daily_cap_marks_exhausted(self) -> None:
        with patch.dict(
            os.environ,
            {"SPOG_ZAI_FREE_CONFIRMED": "true", "SPOG_ZAI_DAILY_REQUESTS": "1"},
        ):
            client = FakeClient(ZAI_MODELS, ALL_AUTH, BASE_HANDLER)
            ledger = self.ledger()
            registry = self.registry(client, ledger)
            choice = dr.ModelChoice("zai", "zai/glm-4.7-flash")
            registry.verify_before_call(choice, daily_success=True)
            with self.assertRaises(dr.ProviderBlocked):
                registry.verify_before_call(choice, daily_success=True)
            self.assertTrue(ledger.exhausted("zai"))
            self.assertNotIn("zai", [item.provider for item in registry.daily_choices("")])

    def test_zai_order_filters_paid_models_and_keeps_preference(self) -> None:
        models = [
            "zai/glm-5.4",
            "zai/glm-4.5-flash",
            "zai/glm-4.7-flash",
            "zai/glm-4.6v-flash",
            "zai/glm-4.7-flashx",
        ]
        self.assertEqual(dr.zai_order(models), ["zai/glm-4.7-flash", "zai/glm-4.5-flash"])

    def test_siliconflow_requires_confirmation_auth_and_allowlist(self) -> None:
        client = FakeClient(SILICONFLOW_MODELS, ALL_AUTH, BASE_HANDLER)
        registry = self.registry(client, self.ledger("l1.json"))
        self.assertFalse(registry.infos["siliconflow"].enabled)
        self.assertIn("SPOG_SILICONFLOW_CONFIRMED", registry.infos["siliconflow"].reason)

        with patch.dict(os.environ, {"SPOG_SILICONFLOW_CONFIRMED": "true"}):
            client = FakeClient(SILICONFLOW_MODELS, {**ALL_AUTH, "siliconflow": False}, BASE_HANDLER)
            registry = self.registry(client, self.ledger("l2.json"))
            self.assertFalse(registry.infos["siliconflow"].enabled)
            self.assertIn("SiliconFlow auth", registry.infos["siliconflow"].reason)

        with patch.dict(os.environ, {"SPOG_SILICONFLOW_CONFIRMED": "true"}):
            client = FakeClient(SILICONFLOW_MODELS, ALL_AUTH, BASE_HANDLER)
            registry = self.registry(client, self.ledger("l3.json"))
            info = registry.infos["siliconflow"]
            self.assertTrue(info.enabled)
            self.assertEqual(info.kind, "daily")
            self.assertEqual(
                info.models,
                [
                    "siliconflow/openai/gpt-oss-120b",
                    "siliconflow/deepseek-ai/DeepSeek-V4-Flash",
                    "siliconflow/Qwen/Qwen3-Coder-30B-A3B-Instruct",
                ],
            )
            self.assertNotIn("siliconflow/deepseek-ai/DeepSeek-V4-Pro", info.models)
            self.assertNotIn("siliconflow/moonshotai/Kimi-K3", info.models)
            self.assertIn("siliconflow", [item.provider for item in registry.daily_choices("")])

    def test_siliconflow_local_daily_cap_marks_exhausted(self) -> None:
        with patch.dict(
            os.environ,
            {"SPOG_SILICONFLOW_CONFIRMED": "true", "SPOG_SILICONFLOW_DAILY_REQUESTS": "1"},
        ):
            client = FakeClient(SILICONFLOW_MODELS, ALL_AUTH, BASE_HANDLER)
            ledger = self.ledger()
            registry = self.registry(client, ledger)
            choice = dr.ModelChoice("siliconflow", "siliconflow/openai/gpt-oss-120b")
            registry.verify_before_call(choice, daily_success=True)
            with self.assertRaises(dr.ProviderBlocked):
                registry.verify_before_call(choice, daily_success=True)
            self.assertTrue(ledger.exhausted("siliconflow"))
            self.assertNotIn("siliconflow", [item.provider for item in registry.daily_choices("")])


class AgentCallTests(BaseCase):
    def make_registry(self) -> tuple[FakeClient, dr.ProviderRegistry, dr.Ledger]:
        client = FakeClient(BASE_MODELS, ALL_AUTH, BASE_HANDLER)
        ledger = self.ledger()
        return client, self.registry(client, ledger), ledger

    def test_normal_text_containing_stop_words_is_not_a_provider_failure(self) -> None:
        choice = dr.ModelChoice("opencode", "opencode/deepseek-v4.1-flash-free")
        text = "The document mentions quota and 429 billing rules; this is normal answer text."

        def handler(role, choice, context_path, audit_path, env_extra, timeout):
            write_audit(audit_path, choice)
            return completed(stdout=text_stdout(text))

        client = FakeClient(BASE_MODELS, ALL_AUTH, handler)
        registry = self.registry(client, self.ledger())
        context = self.dir / "context.md"
        context.write_text("ctx", encoding="utf-8")
        result = dr.call_agent(
            "developer", choice, context, self.dir, client, registry, registry.ledger,
            self.logger(), daily_success=True,
        )
        self.assertEqual(result, text)
        self.assertFalse(registry.ledger.exhausted("opencode"))
        self.assertEqual(len(client.calls), 1)

    def test_error_event_marks_provider_exhausted_without_retry(self) -> None:
        choice = dr.ModelChoice("opencode", "opencode/deepseek-v4.1-flash-free")
        error_event = json.dumps({"type": "error", "error": {"message": "429 rate limit exceeded"}}) + "\n"

        def handler(role, choice, context_path, audit_path, env_extra, timeout):
            write_audit(audit_path, choice)
            return completed(stdout=error_event)

        client = FakeClient(BASE_MODELS, ALL_AUTH, handler)
        registry = self.registry(client, self.ledger())
        context = self.dir / "context.md"
        context.write_text("ctx", encoding="utf-8")
        with self.assertRaises(dr.ProviderCallFailed):
            dr.call_agent(
                "coordinator", choice, context, self.dir, client, registry, registry.ledger,
                self.logger(), daily_success=False,
            )
        self.assertTrue(registry.ledger.exhausted("opencode"))
        self.assertEqual(registry.ledger.provider("opencode")["reason"], "rate limit (HTTP 429)")
        self.assertEqual(len(client.calls), 1)

    def test_provider_failure_reasons_are_fixed_safe_labels(self) -> None:
        cases = [
            ("Free usage limit reached. Subscribe to OpenCode Go", "free daily limit reached"),
            ("User location is not supported for the API use.", "location not supported by provider"),
            ("you have used up your daily free allocation of 10,000 neurons", "daily free quota exhausted"),
            ("HTTP 429: Provider returned error", "rate limit (HTTP 429)"),
            ("HTTP 403 Forbidden <html>detail</html>", "HTTP 403 forbidden/auth"),
            ("401 unauthorized bearer secret-value", "HTTP 401 unauthorized"),
            ("402 payment required", "HTTP 402 payment/billing"),
            ("monthly quota exceeded", "quota/limit exceeded"),
            ("unclassified provider failure with raw detail", "model request failed"),
        ]
        for diagnostic, expected in cases:
            with self.subTest(diagnostic=diagnostic):
                label = dr.classify_provider_failure(diagnostic)
                self.assertEqual(label, expected)
                self.assertNotIn("secret-value", label)
                self.assertNotIn("raw detail", label)

    def test_stderr_429_marks_provider_exhausted(self) -> None:
        choice = dr.ModelChoice("opencode", "opencode/deepseek-v4.1-flash-free")
        client = FakeClient(
            BASE_MODELS, ALL_AUTH,
            lambda role, choice, context_path, audit_path, env_extra, timeout: completed(
                stdout=text_stdout("late"), stderr="HTTP 429 quota exceeded", code=1
            ),
        )
        registry = self.registry(client, self.ledger())
        context = self.dir / "context.md"
        context.write_text("ctx", encoding="utf-8")
        with self.assertRaises(dr.ProviderCallFailed):
            dr.call_agent(
                "coordinator", choice, context, self.dir, client, registry, registry.ledger,
                self.logger(), daily_success=False,
            )
        self.assertTrue(registry.ledger.exhausted("opencode"))
        self.assertEqual(len(client.calls), 1)

    def test_model_audit_mismatch_is_rejected(self) -> None:
        path = self.dir / "audit.jsonl"
        path.write_text(json.dumps({"providerID": "opencode", "modelID": "other-free"}) + "\n", encoding="utf-8")
        with self.assertRaises(dr.RunnerError):
            dr.verify_model_audit(path, dr.ModelChoice("opencode", "opencode/deepseek-v4.1-flash-free"))


class CopilotCliTests(BaseCase):
    def test_provider_is_skipped_without_copilot_cli(self) -> None:
        client = FakeClient(BASE_MODELS, ALL_AUTH, BASE_HANDLER)
        client.copilot_cli = None
        registry = self.registry(client, self.ledger())
        self.assertFalse(registry.infos["github-copilot"].enabled)
        self.assertIn("SPOG_COPILOT_CLI", registry.infos["github-copilot"].reason)

    def test_copilot_cli_output_is_parsed_with_metadata_only_audit(self) -> None:
        script = self.dir / "fake-copilot"
        script.write_text(
            "#!/usr/bin/env python3\n"
            "import json\n"
            "print(json.dumps({'type': 'assistant.message', 'data': {'content': 'VERDICT: APPROVE\\nOK', 'model': 'mai-code-2-flash', 'providerId': 'copilot', 'phase': 'final_answer'}}))\n"
            "print(json.dumps({'type': 'result', 'data': {'exitCode': 0}}))\n",
            encoding="utf-8",
        )
        os.chmod(script, 0o755)
        client = dr.OpenCodeClient("/fake/opencode", self.dir, copilot_cli=str(script))
        context = self.dir / "context.md"
        context.write_text("bounded review context", encoding="utf-8")
        audit = self.dir / "audit.jsonl"
        choice = dr.ModelChoice("github-copilot", "github-copilot/auto")
        completed = client.run_agent("reviewer", choice, context, audit, {}, timeout=20)
        text, payload, saw_error = dr.extract_event_text(completed.stdout)
        self.assertEqual(completed.returncode, 0)
        self.assertFalse(saw_error)
        self.assertEqual(text, "VERDICT: APPROVE\nOK")
        records = dr.verify_model_audit(audit, choice)
        self.assertEqual(records, [{"providerID": "github-copilot", "modelID": "auto", "resolvedModelID": "mai-code-2-flash"}])
        audit_text = audit.read_text(encoding="utf-8")
        self.assertNotIn("bounded review context", audit_text)
        self.assertNotIn("VERDICT", audit_text)
        self.assertEqual(audit.stat().st_mode & 0o777, 0o600)

    def test_copilot_cli_error_stops_without_retrying(self) -> None:
        script = self.dir / "fake-copilot-error"
        script.write_text(
            "#!/usr/bin/env python3\n"
            "import json\n"
            "print(json.dumps({'type': 'session.error', 'data': {'message': 'rate limit exceeded'}}))\n"
            "print(json.dumps({'type': 'result', 'data': {'exitCode': 1}}))\n",
            encoding="utf-8",
        )
        os.chmod(script, 0o755)
        client = dr.OpenCodeClient("/fake/opencode", self.dir, copilot_cli=str(script))
        context = self.dir / "context.md"
        context.write_text("ctx", encoding="utf-8")
        completed = client.run_agent(
            "reviewer",
            dr.ModelChoice("github-copilot", "github-copilot/auto"),
            context,
            self.dir / "audit.jsonl",
            {},
            timeout=20,
        )
        self.assertNotEqual(completed.returncode, 0)
        _, payload, saw_error = dr.extract_event_text(completed.stdout)
        self.assertTrue(saw_error)
        self.assertIn("rate limit", payload.lower())


class StopNoticeTests(BaseCase):
    def make_exhausted_registry(self, handler) -> tuple[FakeClient, dr.ProviderRegistry, dr.Ledger]:
        client = FakeClient(BASE_MODELS, ALL_AUTH, handler)
        ledger = self.ledger()
        registry = self.registry(client, ledger)
        ledger.mark_exhausted("opencode", "daily quota exhausted")
        return client, registry, ledger

    def test_stop_notice_is_not_sent_while_daily_provider_remains(self) -> None:
        client = FakeClient(BASE_MODELS, ALL_AUTH, BASE_HANDLER)
        ledger = self.ledger()
        registry = self.registry(client, ledger)
        sent = dr.maybe_send_stop_notice(registry, client, ledger, self.logger(), self.dir)
        self.assertFalse(sent)
        self.assertEqual(client.calls, [])
        ledger.mark_exhausted("github-copilot", "not a daily provider")
        sent = dr.maybe_send_stop_notice(registry, client, ledger, self.logger(), self.dir)
        self.assertFalse(sent)
        self.assertEqual(client.calls, [])

    def test_stop_notice_is_not_sent_without_daily_exhaustion(self) -> None:
        client = FakeClient(BASE_MODELS, ALL_AUTH, BASE_HANDLER)
        ledger = self.ledger()
        registry = self.registry(client, ledger)
        ledger.mark_exhausted("opencode", "quota")
        # Even with exhausted ledger state, sending requires no usable daily provider.
        # Restore a usable daily provider to prove the guard reads live registry state.
        ledger.provider("opencode")["exhausted"] = False
        ledger.save()
        sent = dr.maybe_send_stop_notice(registry, client, ledger, self.logger(), self.dir)
        self.assertFalse(sent)
        self.assertEqual(client.calls, [])

    def test_stop_notice_is_one_fixed_gigachat_message_per_day(self) -> None:
        def handler(role, choice, context_path, audit_path, env_extra, timeout):
            write_audit(audit_path, choice)
            return completed(stdout=text_stdout("Работа остановлена. Work stopped."))

        client, registry, ledger = self.make_exhausted_registry(handler)
        sent = dr.maybe_send_stop_notice(registry, client, ledger, self.logger(), self.dir)
        self.assertTrue(sent)
        self.assertEqual(len(client.calls), 1)
        role, choice, context = client.calls[0]
        self.assertEqual(role, "notifier")
        self.assertEqual(choice, dr.ModelChoice("gigachat", "gigachat/GigaChat-2-Lite"))
        self.assertIn("Работа Spog Mac остановлена", context)
        self.assertIn("Spog Mac work stopped", context)
        self.assertNotIn("TASKS.md", context)
        self.assertNotIn("Sources/", context)
        self.assertEqual(ledger.data["stop_notice"]["sent"], True)
        self.assertEqual(ledger.data["stop_notice"]["model"], "gigachat/GigaChat-2-Lite")

        # A second run on the same day reuses the recorded result and sends nothing.
        again = dr.maybe_send_stop_notice(registry, client, ledger, self.logger(), self.dir)
        self.assertTrue(again)
        self.assertEqual(len(client.calls), 1)

    def test_stop_notice_failure_is_not_retried(self) -> None:
        client = FakeClient(
            BASE_MODELS, ALL_AUTH,
            lambda role, choice, context_path, audit_path, env_extra, timeout: completed(
                stdout="", stderr="HTTP 402 payment required", code=1
            ),
        )
        ledger = self.ledger()
        registry = self.registry(client, ledger)
        ledger.mark_exhausted("opencode", "daily quota exhausted")
        sent = dr.maybe_send_stop_notice(registry, client, ledger, self.logger(), self.dir)
        self.assertFalse(sent)
        self.assertEqual(len(client.calls), 1)
        self.assertTrue(ledger.exhausted("gigachat"))
        self.assertFalse(ledger.data["stop_notice"]["sent"])

    def test_stop_notice_model_override_uses_listed_model(self) -> None:
        os.environ["SPOG_GIGACHAT_NOTICE_MODEL"] = "gigachat/GigaChat-2"
        client, registry, ledger = self.make_exhausted_registry(BASE_HANDLER)
        self.assertEqual(
            registry.stop_notice_choice(),
            dr.ModelChoice("gigachat", "gigachat/GigaChat-2"),
        )

    def test_stop_notice_can_be_disabled(self) -> None:
        os.environ["SPOG_GIGACHAT_STOP_NOTICE"] = "0"
        client, registry, ledger = self.make_exhausted_registry(BASE_HANDLER)
        self.assertIsNone(registry.stop_notice_choice())
        sent = dr.maybe_send_stop_notice(registry, client, ledger, self.logger(), self.dir)
        self.assertFalse(sent)
        self.assertEqual(client.calls, [])


class GitAndTaskTests(BaseCase):
    def git(self, cwd: Path, *args: str) -> str:
        result = subprocess.run(["git", *args], cwd=str(cwd), capture_output=True, text=True, check=True)
        return result.stdout.strip()

    def init_repo(self) -> tuple[Path, Path, str]:
        origin = self.dir / "origin.git"
        self.git(self.dir, "init", "--bare", str(origin))
        work = self.dir / "work"
        self.git(self.dir, "init", "-b", "main", str(work))
        self.git(work, "config", "user.name", "Test Runner")
        self.git(work, "config", "user.email", "test@example.invalid")
        (work / "Sources" / "SpogMacCore").mkdir(parents=True)
        (work / "Sources" / "SpogMacCore" / "App.swift").write_text("public enum App {}\n", encoding="utf-8")
        (work / "README.md").write_text("# Test\n", encoding="utf-8")
        (work / "TASKS.md").write_text("# Tasks\n", encoding="utf-8")
        (work / "AGENTS.md").write_text("# Rules\n", encoding="utf-8")
        (work / "SECURITY.md").write_text("# Security\n", encoding="utf-8")
        self.git(work, "add", ".")
        self.git(work, "commit", "-m", "base")
        self.git(work, "remote", "add", "origin", str(origin))
        self.git(work, "push", "-u", "origin", "main")
        self.git(work, "checkout", "-b", "codex/opencode-daily-2026-12-17")
        return work, origin, self.git(work, "rev-parse", "HEAD")

    def test_patch_guard_allows_only_safe_text_paths(self) -> None:
        work, _, base = self.init_repo()
        (work / "Sources" / "SpogMacCore" / "New.swift").write_text("public enum New {}\n", encoding="utf-8")
        patch_bytes, paths = dr.inspect_patch(work, base)
        self.assertIn(b"New.swift", patch_bytes)
        self.assertEqual(paths, ["Sources/SpogMacCore/New.swift"])

        (work / ".github" / "workflows").mkdir(parents=True)
        (work / ".github" / "workflows" / "x.yml").write_text("name: x\n", encoding="utf-8")
        with self.assertRaises(dr.RunnerError):
            dr.inspect_patch(work, base)

    def test_patch_guard_rejects_secret_patterns(self) -> None:
        work, _, base = self.init_repo()
        fake_token = "ghp_" + ("A" * 30)
        (work / "README.md").write_text(fake_token + "\n", encoding="utf-8")
        with self.assertRaises(dr.RunnerError) as ctx:
            dr.inspect_patch(work, base)
        self.assertNotIn(fake_token, str(ctx.exception))

    def test_run_task_commits_pushes_and_auto_merges_pr(self) -> None:
        work, origin, base = self.init_repo()

        def handler(role, choice, context_path, audit_path, env_extra, timeout):
            write_audit(audit_path, choice)
            if role == "coordinator":
                return completed(stdout=text_stdout("Task: Add bounded touch file\nPlan: add one Swift file."))
            if role == "researcher":
                return completed(stdout=text_stdout("Research: bounded and safe."))
            if role == "developer":
                target = work / "Sources" / "SpogMacCore" / "Touch.swift"
                target.write_text("public enum Touch {}\n", encoding="utf-8")
                return completed(stdout=text_stdout("Changed Sources/SpogMacCore/Touch.swift"))
            if role == "reviewer":
                return completed(stdout=text_stdout("VERDICT: APPROVE\nNo blocking issues found."))
            raise AssertionError(f"unexpected role {role}")

        client = FakeClient(BASE_MODELS, ALL_AUTH, handler)
        ledger = self.ledger()
        registry = self.registry(client, ledger)
        run_dir = self.dir / "run"
        run_dir.mkdir()
        with patch.object(dr, "run_local_checks", return_value=(True, "swift build and swift test passed", "")), \
             patch.object(dr, "publish_and_merge_pr", return_value="https://github.com/Koika19/spog-mac/pull/99"):
            status, entry = dr.run_task(
                explicit_task=None,
                preferred_model=dr.DEFAULT_MODEL,
                attempted_hashes=set(),
                attempted_labels=[],
                base_sha=base,
                branch="codex/opencode-daily-2026-12-17",
                base_branch="main",
                worktree=work,
                run_dir=run_dir,
                client=client,
                registry=registry,
                ledger=ledger,
                logger=self.logger(),
            )
        self.assertEqual(status, "success")
        assert entry is not None
        self.assertEqual(entry["title"], "Add bounded touch file")
        self.assertEqual(entry["pr"], "https://github.com/Koika19/spog-mac/pull/99")
        self.assertTrue(entry["merged"])
        self.assertEqual(entry["models"]["coordinator"], "opencode/deepseek-v4.1-flash-free")
        self.assertEqual(entry["models"]["reviewer"], "github-copilot/auto")
        self.assertEqual([call[0] for call in client.calls], ["coordinator", "researcher", "developer", "reviewer"])
        changed = self.git(work, "show", "--name-only", "--pretty=format:", "HEAD").splitlines()
        self.assertEqual([line for line in changed if line], ["Sources/SpogMacCore/Touch.swift"])
        remote_head = self.git(origin, "rev-parse", "refs/heads/codex/opencode-daily-2026-12-17")
        self.assertEqual(remote_head, self.git(work, "rev-parse", "HEAD"))
        self.assertEqual(len(ledger.data["tasks"]), 1)

    def test_failed_task_is_marked_attempted_and_not_repeated(self) -> None:
        work, _, base = self.init_repo()

        def handler(role, choice, context_path, audit_path, env_extra, timeout):
            write_audit(audit_path, choice)
            if role == "coordinator":
                return completed(stdout=text_stdout("Task: Add bounded touch file\nPlan: add one Swift file."))
            if role == "researcher":
                return completed(stdout=text_stdout("Research: bounded and safe."))
            if role == "developer":
                return completed(stdout=text_stdout("No changes made."))
            raise AssertionError(f"unexpected role {role}")

        client = FakeClient(BASE_MODELS, ALL_AUTH, handler)
        ledger = self.ledger()
        registry = self.registry(client, ledger)
        run_dir = self.dir / "run"
        run_dir.mkdir()
        attempted_hashes: set[str] = set()
        attempted_labels: list[str] = []
        kwargs = dict(
            explicit_task=None,
            preferred_model=dr.DEFAULT_MODEL,
            attempted_hashes=attempted_hashes,
            attempted_labels=attempted_labels,
            base_sha=base,
            branch="codex/opencode-daily-2026-12-17",
            base_branch="main",
            worktree=work,
            run_dir=run_dir,
            client=client,
            registry=registry,
            ledger=ledger,
            logger=self.logger(),
        )
        status, entry = dr.run_task(**kwargs)
        self.assertEqual(status, "failed")
        self.assertIsNone(entry)
        self.assertEqual(len(attempted_hashes), 1)
        self.assertEqual(attempted_labels, ["Add bounded touch file"])

        status, entry = dr.run_task(**kwargs)
        self.assertEqual(status, "no_task")
        self.assertIsNone(entry)
        self.assertEqual([call[0] for call in client.calls], ["coordinator", "researcher", "developer", "coordinator"])

    def test_duplicate_title_with_different_plan_is_rejected(self) -> None:
        work, _, base = self.init_repo()

        def handler(role, choice, context_path, audit_path, env_extra, timeout):
            write_audit(audit_path, choice)
            if role == "coordinator":
                return completed(stdout=text_stdout("TASK: add  BOUNDED touch-file!!\nPlan: a different plan hash."))
            raise AssertionError(f"unexpected role {role}")

        client = FakeClient(BASE_MODELS, ALL_AUTH, handler)
        ledger = self.ledger()
        registry = self.registry(client, ledger)
        run_dir = self.dir / "run"
        run_dir.mkdir()
        status, entry = dr.run_task(
            explicit_task=None,
            preferred_model=dr.DEFAULT_MODEL,
            attempted_hashes=set(),
            attempted_labels=["Add bounded touch file"],
            base_sha=base,
            branch="codex/opencode-daily-2026-12-17",
            base_branch="main",
            worktree=work,
            run_dir=run_dir,
            client=client,
            registry=registry,
            ledger=ledger,
            logger=self.logger(),
        )
        self.assertEqual(status, "no_task")
        self.assertIsNone(entry)
        self.assertEqual([call[0] for call in client.calls], ["coordinator"])

    def test_publish_and_merge_pr_creates_and_merges_ready_pr(self) -> None:
        work, _, _ = self.init_repo()
        ledger = self.ledger()
        listed = completed(stdout="[]")
        created = completed(stdout="https://github.com/Koika19/spog-mac/pull/12\n")
        merged = completed(stdout="")
        with patch.object(dr.shutil, "which", return_value="/usr/bin/gh"), \
             patch.object(dr, "run_command", side_effect=[listed, created, merged]) as run_command:
            url = dr.publish_and_merge_pr(
                work, "codex/opencode-daily-2026-12-17", "main", self.dir, ledger, self.logger()
            )
        self.assertEqual(url, "https://github.com/Koika19/spog-mac/pull/12")
        self.assertEqual(run_command.call_count, 3)
        create_args = run_command.call_args_list[1].args[0]
        self.assertEqual(create_args[1:4], ["pr", "create", "--base"])
        self.assertNotIn("--draft", create_args)
        merge_args = run_command.call_args_list[2].args[0]
        self.assertEqual(
            merge_args[1:4], ["pr", "merge", "https://github.com/Koika19/spog-mac/pull/12"]
        )
        self.assertIn("--merge", merge_args)
        self.assertIn("created and merged", (self.dir / "runner.log").read_text(encoding="utf-8"))

    def test_publish_and_merge_pr_updates_existing_ready_pr_and_merges(self) -> None:
        work, _, _ = self.init_repo()
        ledger = self.ledger()
        listed = completed(stdout=json.dumps([{"number": 6, "url": "https://github.com/Koika19/spog-mac/pull/6", "isDraft": False}]))
        edited = completed(stdout="")
        merged = completed(stdout="")
        with patch.object(dr.shutil, "which", return_value="/usr/bin/gh"), \
             patch.object(dr, "run_command", side_effect=[listed, edited, merged]) as run_command:
            url = dr.publish_and_merge_pr(
                work, "codex/opencode-daily-2026-12-17", "main", self.dir, ledger, self.logger()
            )
        self.assertEqual(url, "https://github.com/Koika19/spog-mac/pull/6")
        self.assertEqual(run_command.call_count, 3)
        self.assertEqual(run_command.call_args_list[1].args[0][1:4], ["pr", "edit", "6"])
        self.assertIn("--body-file", run_command.call_args_list[1].args[0])
        self.assertEqual(
            run_command.call_args_list[2].args[0][1:4],
            ["pr", "merge", "https://github.com/Koika19/spog-mac/pull/6"],
        )

    def test_publish_and_merge_pr_marks_draft_ready_then_merges(self) -> None:
        work, _, _ = self.init_repo()
        ledger = self.ledger()
        listed = completed(stdout=json.dumps([{"number": 6, "url": "https://github.com/Koika19/spog-mac/pull/6", "isDraft": True}]))
        edited = completed(stdout="")
        ready = completed(stdout="")
        merged = completed(stdout="")
        with patch.object(dr.shutil, "which", return_value="/usr/bin/gh"), \
             patch.object(dr, "run_command", side_effect=[listed, edited, ready, merged]) as run_command:
            url = dr.publish_and_merge_pr(
                work, "codex/opencode-daily-2026-12-17", "main", self.dir, ledger, self.logger()
            )
        self.assertEqual(url, "https://github.com/Koika19/spog-mac/pull/6")
        self.assertEqual(run_command.call_count, 4)
        self.assertEqual(run_command.call_args_list[2].args[0][1:4], ["pr", "ready", "6"])
        self.assertEqual(run_command.call_args_list[3].args[0][1:3], ["pr", "merge"])

    def test_publish_and_merge_pr_reports_merge_failure(self) -> None:
        work, _, _ = self.init_repo()
        ledger = self.ledger()
        listed = completed(stdout="[]")
        created = completed(stdout="https://github.com/Koika19/spog-mac/pull/12\n")
        failed = completed(stderr="merge conflict", code=1)
        with patch.object(dr.shutil, "which", return_value="/usr/bin/gh"), \
             patch.object(dr, "run_command", side_effect=[listed, created, failed]):
            with self.assertRaisesRegex(dr.RunnerError, "gh could not merge PR"):
                dr.publish_and_merge_pr(
                    work, "codex/opencode-daily-2026-12-17", "main", self.dir, ledger, self.logger()
                )

    def test_publish_and_merge_pr_retries_transient_gh_list_failure(self) -> None:
        work, _, _ = self.init_repo()
        ledger = self.ledger()
        failed = completed(stderr="temporary network error", code=1)
        listed = completed(stdout=json.dumps([{"number": 6, "url": "https://github.com/Koika19/spog-mac/pull/6", "isDraft": True}]))
        edited = completed(stdout="")
        ready = completed(stdout="")
        merged = completed(stdout="")
        with patch.object(dr.shutil, "which", return_value="/usr/bin/gh"), \
             patch.object(dr, "run_command", side_effect=[failed, listed, edited, ready, merged]) as run_command, \
             patch.object(dr.time, "sleep", return_value=None):
            url = dr.publish_and_merge_pr(
                work, "codex/opencode-daily-2026-12-17", "main", self.dir, ledger, self.logger()
            )
        self.assertEqual(url, "https://github.com/Koika19/spog-mac/pull/6")
        self.assertEqual(run_command.call_count, 5)
        self.assertEqual(run_command.call_args_list[0].args[0][1:3], ["pr", "list"])
        self.assertEqual(run_command.call_args_list[2].args[0][1:4], ["pr", "edit", "6"])
        self.assertEqual(run_command.call_args_list[4].args[0][1:3], ["pr", "merge"])

    def test_publish_and_merge_pr_gives_up_after_three_gh_list_failures(self) -> None:
        work, _, _ = self.init_repo()
        ledger = self.ledger()
        failed = completed(stderr="network unavailable", code=1)
        with patch.object(dr.shutil, "which", return_value="/usr/bin/gh"), \
             patch.object(dr, "run_command", side_effect=[failed, failed, failed]) as run_command, \
             patch.object(dr.time, "sleep", return_value=None) as sleep:
            with self.assertRaisesRegex(dr.RunnerError, "gh could not inspect existing pull requests"):
                dr.publish_and_merge_pr(
                    work, "codex/opencode-daily-2026-12-17", "main", self.dir, ledger, self.logger()
                )
        self.assertEqual(run_command.call_count, 3)
        self.assertEqual([call.args[0] for call in sleep.call_args_list], [2, 4])

    def test_role_prompts_forbid_unverified_sources_and_checks(self) -> None:
        self.assertIn("Do not assume internet access or live manual checks", dr.ROLE_PROMPT["coordinator"])
        self.assertIn("Do not invent sources or dates", dr.ROLE_PROMPT["researcher"])
        self.assertIn("Never invent sources", dr.ROLE_PROMPT["developer"])
        self.assertIn("Reject invented sources", dr.ROLE_PROMPT["reviewer"])

    def test_routing_preview(self) -> None:
        """Each role gets a situational model; the reviewer stays independent."""
        client = FakeClient(BASE_MODELS, ALL_AUTH, BASE_HANDLER)
        registry = self.registry(client, self.ledger())
        preview = dict(registry.routing_preview())
        self.assertEqual(set(preview), {"coordinator", "researcher", "developer", "reviewer", "notifier"})

        self.assertEqual(preview["coordinator"], dr.ModelChoice("opencode", "opencode/deepseek-v4.1-flash-free"))
        self.assertEqual(preview["developer"], preview["coordinator"])
        # Lighter research model is selected for summarized research on the same provider.
        self.assertEqual(preview["researcher"], dr.ModelChoice("opencode", "opencode/mimo-v2.6-flash-free"))
        self.assertNotEqual(preview["researcher"].model, preview["coordinator"].model)
        # Long-term providers appear only for independent review and the fixed stop notice.
        self.assertEqual(preview["reviewer"], dr.ModelChoice("github-copilot", "github-copilot/auto"))
        self.assertNotEqual(preview["reviewer"].provider, preview["developer"].provider)
        self.assertEqual(preview["notifier"], dr.ModelChoice("gigachat", "gigachat/GigaChat-2-Lite"))

    def test_routing_preview_skips_exhausted_provider(self) -> None:
        """An exhausted daily provider is skipped and the next daily provider is routed."""
        env = {
            "SPOG_CLOUDFLARE_FREE_CONFIRMED": "true",
            "CLOUDFLARE_ACCOUNT_ID": "account-placeholder",
            "CLOUDFLARE_API_KEY": "key-placeholder",
        }
        with patch.dict(os.environ, env):
            client = FakeClient(COHERE_MODELS, COHERE_AUTH, BASE_HANDLER)
            ledger = self.ledger()
            registry = self.registry(client, ledger)
            ledger.mark_exhausted("opencode", "quota")
            preview = dict(registry.routing_preview())
        self.assertEqual(preview["coordinator"], dr.ModelChoice("cohere", "cohere/command-a-reasoning-08-2025"))
        self.assertEqual(preview["developer"], dr.ModelChoice("cohere", "cohere/north-mini-code-1.0"))
        self.assertEqual(preview["researcher"].provider, "cloudflare")
        self.assertNotEqual(preview["reviewer"].provider, preview["developer"].provider)
        self.assertNotEqual(preview["reviewer"].model, preview["developer"].model)

    def test_role_env_overrides_are_allowlisted_per_role(self) -> None:
        """Explicit role model overrides must be listed and allowed for that role."""
        client = FakeClient(BASE_MODELS, ALL_AUTH, BASE_HANDLER)
        registry = self.registry(client, self.ledger())

        with patch.dict(os.environ, {"SPOG_RESEARCHER_MODEL": "gigachat/GigaChat-2"}):
            self.assertIsNone(registry.role_override("researcher"))
        with patch.dict(os.environ, {"SPOG_COORDINATOR_MODEL": "opencode/mimo-v2.6-flash-free"}):
            self.assertEqual(
                registry.coordinator_choice(),
                dr.ModelChoice("opencode", "opencode/mimo-v2.6-flash-free"),
            )
        with patch.dict(os.environ, {"SPOG_NOTIFIER_MODEL": "gigachat/GigaChat-2"}):
            self.assertEqual(registry.stop_notice_choice(), dr.ModelChoice("gigachat", "gigachat/GigaChat-2"))
        with patch.dict(os.environ, {"SPOG_REVIEWER_MODEL": "github-copilot/auto"}):
            developer = registry.developer_choice(registry.coordinator_choice())
            self.assertEqual(registry.reviewer_choices(developer, daily_success=True)[0],
                             dr.ModelChoice("github-copilot", "github-copilot/auto"))

    def test_routing_preview_no_daily_providers(self) -> None:
        """Test that no preview is returned when no daily providers are available."""
        client = FakeClient(BASE_MODELS, ALL_AUTH, BASE_HANDLER)
        ledger = self.ledger()
        registry = self.registry(client, ledger)
        ledger.mark_exhausted("opencode", "test")
        self.assertFalse(registry.has_daily(""))
        self.assertEqual(registry.routing_preview(), [])

    def test_routing_preview_preferred_model(self) -> None:
        """Test routing preview with a preferred model set."""
        client = FakeClient(BASE_MODELS, ALL_AUTH, BASE_HANDLER)
        ledger = self.ledger()
        registry = self.registry(client, ledger)
        self.assertTrue(registry.has_daily(""))

        preferred = "opencode/deepseek-v4.1-flash-free"
        preview = registry.routing_preview(preferred_model=preferred)
        self.assertTrue(len(preview) > 0)
        coord_model = preview[0][1].model
        self.assertEqual(coord_model, preferred)

    def test_preferred_model_switches_after_its_provider_hits_limit(self) -> None:
        """An exhausted preferred provider is skipped and the next daily provider is chosen."""
        with patch.dict(os.environ, {"SPOG_GEMINI_FREE_CONFIRMED": "true"}):
            client = FakeClient(GEMINI_MODELS, ALL_AUTH, BASE_HANDLER)
            ledger = self.ledger()
            registry = self.registry(client, ledger)
            preferred = "opencode/deepseek-v4.1-flash-free"
            self.assertEqual(
                registry.coordinator_choices(preferred)[0],
                dr.ModelChoice("opencode", "opencode/deepseek-v4.1-flash-free"),
            )
            ledger.mark_exhausted("opencode", "free daily limit reached")
            choices = registry.coordinator_choices(preferred)
            self.assertEqual(choices[0].provider, "gemini")
            ledger.mark_exhausted("gemini", "free daily limit reached")
            self.assertEqual(registry.coordinator_choices(preferred), [])


class AutoSwitchTaskTests(BaseCase):
    def git(self, cwd: Path, *args: str) -> str:
        result = subprocess.run(["git", *args], cwd=str(cwd), capture_output=True, text=True, check=True)
        return result.stdout.strip()

    def init_repo(self) -> tuple[Path, Path, str]:
        origin = self.dir / "origin.git"
        self.git(self.dir, "init", "--bare", str(origin))
        work = self.dir / "work"
        self.git(self.dir, "init", "-b", "main", str(work))
        self.git(work, "config", "user.name", "Test Runner")
        self.git(work, "config", "user.email", "test@example.invalid")
        (work / "Sources" / "SpogMacCore").mkdir(parents=True)
        (work / "Sources" / "SpogMacCore" / "App.swift").write_text("public enum App {}\n", encoding="utf-8")
        (work / "README.md").write_text("# Test\n", encoding="utf-8")
        (work / "TASKS.md").write_text("# Tasks\n", encoding="utf-8")
        (work / "AGENTS.md").write_text("# Rules\n", encoding="utf-8")
        (work / "SECURITY.md").write_text("# Security\n", encoding="utf-8")
        self.git(work, "add", ".")
        self.git(work, "commit", "-m", "base")
        self.git(work, "remote", "add", "origin", str(origin))
        self.git(work, "push", "-u", "origin", "main")
        self.git(work, "checkout", "-b", "codex/opencode-daily-2026-12-20")
        return work, origin, self.git(work, "rev-parse", "HEAD")

    def _task_kwargs(self, work, base, client, registry, ledger):
        run_dir = self.dir / f"run-{id(client)}"
        run_dir.mkdir(exist_ok=True)
        return dict(
            explicit_task=None,
            preferred_model=dr.DEFAULT_MODEL,
            attempted_hashes=set(),
            attempted_labels=[],
            base_sha=base,
            branch="codex/opencode-daily-2026-12-20",
            base_branch="main",
            worktree=work,
            run_dir=run_dir,
            client=client,
            registry=registry,
            ledger=ledger,
            logger=self.logger(),
        )

    def test_run_task_switches_coordinator_model_when_free_limit_hits(self) -> None:
        work, _, base = self.init_repo()
        limit_event = json.dumps(
            {"type": "error", "error": {"message": "FreeUsageLimitError: free usage limit reached"}}
        ) + "\n"

        def handler(role, choice, context_path, audit_path, env_extra, timeout):
            if role == "coordinator" and choice.provider == "opencode":
                return completed(stdout=limit_event, code=1)
            write_audit(audit_path, choice)
            if role == "coordinator":
                return completed(stdout=text_stdout("TASK: Add bounded touch file\nPlan: add one Swift file."))
            if role == "researcher":
                return completed(stdout=text_stdout("Research: bounded and safe."))
            if role == "developer":
                (work / "Sources" / "SpogMacCore" / "Touch.swift").write_text("public enum Touch {}\n", encoding="utf-8")
                return completed(stdout=text_stdout("Changed Sources/SpogMacCore/Touch.swift"))
            if role == "reviewer":
                return completed(stdout=text_stdout("VERDICT: APPROVE\nNo blocking issues found."))
            raise AssertionError(f"{role} {choice}")

        with patch.dict(os.environ, {"SPOG_GEMINI_FREE_CONFIRMED": "true"}), \
             patch.object(dr, "run_local_checks", return_value=(True, "swift build and swift test passed", "")), \
             patch.object(dr, "publish_and_merge_pr", return_value="https://github.com/Koika19/spog-mac/pull/99"):
            client = FakeClient(GEMINI_MODELS, ALL_AUTH, handler)
            ledger = self.ledger()
            registry = self.registry(client, ledger)
            status, entry = dr.run_task(**self._task_kwargs(work, base, client, registry, ledger))
        self.assertEqual(status, "success")
        assert entry is not None
        self.assertEqual(entry["models"]["coordinator"], "google/gemini-3.6-flash")
        self.assertTrue(ledger.exhausted("opencode"))
        self.assertEqual(ledger.provider("opencode")["reason"], "free daily limit reached")
        self.assertEqual(
            client.calls[0][:2],
            ("coordinator", dr.ModelChoice("opencode", "opencode/deepseek-v4.1-flash-free")),
        )
        self.assertEqual(
            client.calls[1][:2],
            ("coordinator", dr.ModelChoice("gemini", "google/gemini-3.6-flash")),
        )
        log = (self.dir / "runner.log").read_text(encoding="utf-8")
        self.assertIn("coordinator: automatic switch to google/gemini-3.6-flash", log)

    def test_run_task_switches_researcher_model_when_limit_hits(self) -> None:
        work, _, base = self.init_repo()

        def handler(role, choice, context_path, audit_path, env_extra, timeout):
            if role == "researcher" and choice.provider == "opencode":
                return completed(
                    stdout=json.dumps({"type": "error", "error": {"message": "429 rate limit exceeded"}}) + "\n",
                    code=1,
                )
            write_audit(audit_path, choice)
            if role == "coordinator":
                return completed(stdout=text_stdout("TASK: Add bounded touch file\nPlan: add one Swift file."))
            if role == "researcher":
                return completed(stdout=text_stdout("Research: bounded and safe."))
            if role == "developer":
                (work / "Sources" / "SpogMacCore" / "Touch.swift").write_text("public enum Touch {}\n", encoding="utf-8")
                return completed(stdout=text_stdout("Changed Sources/SpogMacCore/Touch.swift"))
            if role == "reviewer":
                return completed(stdout=text_stdout("VERDICT: APPROVE\nNo blocking issues found."))
            raise AssertionError(f"{role} {choice}")

        with patch.dict(os.environ, {"SPOG_GEMINI_FREE_CONFIRMED": "true"}), \
             patch.object(dr, "run_local_checks", return_value=(True, "swift build and swift test passed", "")), \
             patch.object(dr, "publish_and_merge_pr", return_value="https://github.com/Koika19/spog-mac/pull/99"):
            client = FakeClient(GEMINI_MODELS, ALL_AUTH, handler)
            ledger = self.ledger()
            registry = self.registry(client, ledger)
            status, entry = dr.run_task(**self._task_kwargs(work, base, client, registry, ledger))
        self.assertEqual(status, "success")
        assert entry is not None
        self.assertEqual(entry["models"]["researcher"], "google/gemini-3.5-flash-lite")
        self.assertEqual(entry["models"]["developer"], "google/gemini-3.5-flash-lite")
        self.assertTrue(ledger.exhausted("opencode"))
        self.assertEqual(ledger.provider("opencode")["reason"], "rate limit (HTTP 429)")
        self.assertEqual(
            client.calls[1][:2],
            ("researcher", dr.ModelChoice("opencode", "opencode/mimo-v2.6-flash-free")),
        )
        self.assertEqual(
            client.calls[2][:2],
            ("researcher", dr.ModelChoice("gemini", "google/gemini-3.5-flash-lite")),
        )

    def test_run_task_switches_developer_model_and_rolls_back_partial_files(self) -> None:
        work, _, base = self.init_repo()

        def handler(role, choice, context_path, audit_path, env_extra, timeout):
            write_audit(audit_path, choice)
            if role == "coordinator":
                return completed(stdout=text_stdout("TASK: Add bounded touch file\nPlan: add one Swift file."))
            if role == "researcher":
                return completed(stdout=text_stdout("Research: bounded and safe."))
            if role == "developer" and choice.provider == "opencode":
                (work / "Sources" / "SpogMacCore" / "Partial.swift").write_text("partial\n", encoding="utf-8")
                return completed(stdout=text_stdout("partial"), stderr="HTTP 429 rate limit exceeded", code=1)
            if role == "developer":
                (work / "Sources" / "SpogMacCore" / "Touch.swift").write_text("public enum Touch {}\n", encoding="utf-8")
                return completed(stdout=text_stdout("Changed Sources/SpogMacCore/Touch.swift"))
            if role == "reviewer":
                return completed(stdout=text_stdout("VERDICT: APPROVE\nNo blocking issues found."))
            raise AssertionError(f"{role} {choice}")

        with patch.dict(os.environ, {"SPOG_GEMINI_FREE_CONFIRMED": "true"}), \
             patch.object(dr, "run_local_checks", return_value=(True, "swift build and swift test passed", "")), \
             patch.object(dr, "publish_and_merge_pr", return_value="https://github.com/Koika19/spog-mac/pull/99"):
            client = FakeClient(GEMINI_MODELS, ALL_AUTH, handler)
            ledger = self.ledger()
            registry = self.registry(client, ledger)
            status, entry = dr.run_task(**self._task_kwargs(work, base, client, registry, ledger))
        self.assertEqual(status, "success")
        assert entry is not None
        self.assertEqual(entry["models"]["developer"], "google/gemini-3.5-flash-lite")
        self.assertTrue(ledger.exhausted("opencode"))
        self.assertEqual(ledger.provider("opencode")["reason"], "rate limit (HTTP 429)")
        self.assertFalse((work / "Sources" / "SpogMacCore" / "Partial.swift").exists())
        changed = self.git(work, "show", "--name-only", "--pretty=format:", "HEAD").splitlines()
        self.assertEqual([line for line in changed if line], ["Sources/SpogMacCore/Touch.swift"])
        self.assertEqual(
            [call[:2] for call in client.calls if call[0] == "developer"],
            [
                ("developer", dr.ModelChoice("opencode", "opencode/deepseek-v4.1-flash-free")),
                ("developer", dr.ModelChoice("gemini", "google/gemini-3.5-flash-lite")),
            ],
        )

    def test_run_task_switches_reviewer_candidate_when_limit_hits(self) -> None:
        work, _, base = self.init_repo()

        def handler(role, choice, context_path, audit_path, env_extra, timeout):
            if role == "reviewer" and choice.provider == "github-copilot":
                return completed(stdout=text_stdout("late"), stderr="HTTP 429 rate limit exceeded", code=1)
            write_audit(audit_path, choice)
            if role == "coordinator":
                return completed(stdout=text_stdout("TASK: Add bounded touch file\nPlan: add one Swift file."))
            if role == "researcher":
                return completed(stdout=text_stdout("Research: bounded and safe."))
            if role == "developer":
                (work / "Sources" / "SpogMacCore" / "Touch.swift").write_text("public enum Touch {}\n", encoding="utf-8")
                return completed(stdout=text_stdout("Changed Sources/SpogMacCore/Touch.swift"))
            if role == "reviewer":
                return completed(stdout=text_stdout("VERDICT: APPROVE\nNo blocking issues found."))
            raise AssertionError(f"{role} {choice}")

        with patch.object(dr, "run_local_checks", return_value=(True, "swift build and swift test passed", "")), \
             patch.object(dr, "publish_and_merge_pr", return_value="https://github.com/Koika19/spog-mac/pull/99"):
            client = FakeClient(BASE_MODELS, ALL_AUTH, handler)
            ledger = self.ledger()
            registry = self.registry(client, ledger)
            status, entry = dr.run_task(**self._task_kwargs(work, base, client, registry, ledger))
        self.assertEqual(status, "success")
        assert entry is not None
        self.assertEqual(entry["models"]["reviewer"], "gigachat/GigaChat-2")
        self.assertTrue(ledger.exhausted("github-copilot"))
        self.assertEqual(
            [call[:2] for call in client.calls if call[0] == "reviewer"],
            [
                ("reviewer", dr.ModelChoice("github-copilot", "github-copilot/auto")),
                ("reviewer", dr.ModelChoice("gigachat", "gigachat/GigaChat-2")),
            ],
        )


if __name__ == "__main__":
    unittest.main()
