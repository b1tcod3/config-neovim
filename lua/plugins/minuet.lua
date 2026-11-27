local function get_opencode_go_api_key()
    local env_key = vim.env.OPENCODE_GO_API_KEY
    if env_key and env_key ~= "" then
        return env_key
    end

    local auth_path = vim.fn.expand("~/.local/share/opencode/auth.json")
    local file = io.open(auth_path, "r")
    if not file then
        return ""
    end

    local ok, auth = pcall(vim.json.decode, file:read("*a"))
    file:close()

    if not ok or type(auth) ~= "table" then
        return ""
    end

    local entry = auth["opencode-go"]
    if type(entry) == "table" and type(entry.key) == "string" then
        return entry.key
    end

    return ""
end

local opencode_api_key = get_opencode_go_api_key()
if opencode_api_key == "" then
    opencode_api_key = "missing"
    vim.notify(
        "Minuet: no se encontró la clave de OpenCode Go. Ejecuta `opencode auth login` o define OPENCODE_GO_API_KEY.",
        vim.log.levels.WARN
    )
end

local opencode_session = string.format("ses_minuet_%d_%d", vim.fn.getpid(), os.time())

return {
    {
        "milanglacier/minuet-ai.nvim",

        -- Minuet registra su autocmd de FileType durante el setup. Si se carga
        -- con InsertEnter, el buffer actual ya pasó por FileType y no activa
        -- el auto-trigger; por eso se carga al inicio.
        lazy = false,

        config = function()
            require("minuet").setup({
                provider = "openai_compatible",

                -- Frecuencia y timeout (ms / segundos). Entero: esta versión
                -- de curl rechaza "2.5" según el locale.
                request_timeout = 3,
                throttle = 1500,
                debounce = 600,

                -- Una petición por disparo.
                n_completions = 1,

                provider_options = {
                    openai_compatible = {
                        -- Minuet interpreta un string como nombre de variable de
                        -- entorno, así que aquí se pasa una función con la clave.
                        api_key = function()
                            return opencode_api_key
                        end,
                        name = "OpenCode Go",
                        end_point = "https://opencode.ai/inference/go/openai/v1/chat/completions",
                        -- Modelos Go disponibles: deepseek-v4.1-flash y deepseek-v4-pro.
                        model = "deepseek-v4.1-flash",
                        optional = {
                            max_tokens = 128,
                            top_p = 0.9,
                            -- Evita el razonamiento y reduce la latencia.
                            thinking = { type = "disabled" },
                        },
                        transform = {
                            function(request)
                                request.headers = request.headers or {}
                                request.headers["x-opencode-session"] = opencode_session
                                request.headers["User-Agent"] = "minuet-ai.nvim/1.0"
                                return request
                            end,
                        },
                    },
                },

                virtualtext = {
                    auto_trigger_ft = {
                        "lua",
                        "python",
                        "javascript",
                        "javascriptreact",
                        "typescript",
                        "typescriptreact",
                        "go",
                        "rust",
                        "php",
                        "blade",
                        "html",
                        "css",
                        "scss",
                        "astro",
                        "vue",
                        "svelte",
                    },

                    -- No mostrar ghost text mientras el menú de blink está abierto.
                    show_on_completion_menu = false,

                    keymap = {
                        -- C-j conserva el atajo que ya usabas con Copilot.
                        accept = "<C-j>",
                        accept_line = "<A-l>",
                        accept_word = "<A-w>",
                        accept_n_lines = "<A-z>",
                        -- A-[ es poco fiable en muchos terminales (ESC + "[").
                        prev = "<A-,>",
                        next = "<A-.>",
                        dismiss = "<A-e>",
                    },
                },
            })
        end,
    },
}
