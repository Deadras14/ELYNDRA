# ELYNDRA FREEAI PROVIDER SETUP

## FreeAI Endpoint and Chat Completions Setup

### API Configuration
- **Base URL**: https://www.freeai.com/api/v1
- **API format**: OpenAI-compatible Chat Completions
- **Chat endpoint**: POST /api/v1/chat/completions
- **Models endpoint**: GET /api/v1/models
- **Authentication**: Bearer token using environment variable

### Environment Variable
- **Name**: FREEAI_API_KEY
- **Source**: Read only from local environment, never from source code or prompts
- **Format**: Plain text value in environment, not embedded in any file
- **.env.example**: Contains only `FREEAI_API_KEY=` — no actual key

### Provider Settings (Recommended)
- **Provider label**: FreeAI
- **Base URL**: https://www.freeai.com/api/v1
- **API format**: OpenAI-compatible Chat Completions
- **Model**: auto/coding:free
- **API key environment variable**: FREEAI_API_KEY

### Incompatibility Warning: /responses and /messages
- The coding agent may only support OpenAI-compatible Chat Completions format
- **/responses endpoint**: Not natively supported without an adapter
- **/messages endpoint**: Not natively supported without an adapter
- **Do not configure** these endpoints; they are incompatible with the Chat Completions protocol
- If the coding agent only supports Responses or Messages, report the incompatibility and use a supported Chat Completions provider setting or an approved adapter
- **Never pretend compatibility** — use the correct protocol or an adapter

### Auto-Routing Variability
- Auto-routing can swap underlying models between requests
- Response quality can vary between different underlying models
- One request may route to a different provider than the next
- **Recommendation**: Use auto routes for bounded tasks only (isolated scripts, small files, boilerplate, debugging, prototypes)
- **Do not rely** on one auto-routed response to author or refactor entire multi-file architecture
- Keep architecture decisions in project documentation, split work into small tasks, review diffs and run tests

### Third-Party Data/Training Warning
- Inputs may be sent to rotating third-party providers
- These providers may train on user inputs
- **Never send**: API keys, secrets, credentials, confidential material, or proprietary code
- **Only send**: Minimal, non-sensitive task context and isolated code snippets
- **FreeAI is a development-time assistant only**: The shipped game must not contain the key or call the coding API

### Recommended Bounded Coding Workflow
1. Configure coding agent with FreeAI using the settings above
2. Test connectivity with a harmless non-sensitive sample (see Rule 12 below)
3. Use for: isolated Blender Python scripts, small GDScript files, boilerplate, targeted debugging, prototypes
4. Split architecture work into small, reviewable tasks
5. Keep all architecture decisions in project documentation
6. Never rely on one response to author entire multi-file systems
7. If FreeAI is unavailable, continue with local tools and document provider status
8. Never send secrets or proprietary source to FreeAI

### Configuration Checklist
- [ ] FREEAI_API_KEY environment variable set (value kept secret)
- [ ] Coding agent configured with OpenAI-compatible Chat Completions
- [ ] Base URL: https://www.freeai.com/api/v1
- [ ] Model: auto/coding:free
- [ ] /responses and /messages NOT configured
- [ ] .env.example created with FREEAI_API_KEY= only
- [ ] .gitignore includes .env
- [ ] No API key in project files, logs, or prompts
- [ ] Only minimal non-sensitive context sent to coding API
- [ ] Test sample executed successfully before relying on agent