-- nvim-jdtls: Java LSP (jdtls) integration; configures Gradle and JDK runtimes.
local jdk17 = "/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home"
local jdk25 = "/opt/homebrew/opt/openjdk/libexec/openjdk.jdk/Contents/Home"

-- jdtls imports Gradle through Buildship, which does not understand the Android
-- Gradle plugin: modules get no source folders, so hover and references are empty.
-- For Android projects, skip the Gradle import and list the sources and SDK jar directly.
local function android_settings(root)
  local build_files = vim.fn.glob(root .. "/*/build.gradle*", false, true)
  local compile_sdk
  for _, file in ipairs(build_files) do
    compile_sdk = table.concat(vim.fn.readfile(file), "\n"):match("compileSdk%s*=?%s*(%d+)")
    if compile_sdk then break end
  end
  if not compile_sdk then return nil end

  local sources = {}
  for _, file in ipairs(build_files) do
    local module = vim.fs.basename(vim.fs.dirname(file))
    for _, dir in ipairs({ "/src/main/java", "/build/generated/source/buildConfig/debug" }) do
      if vim.fn.isdirectory(root .. "/" .. module .. dir) == 1 then
        table.insert(sources, module .. dir)
      end
    end
  end

  local sdk = vim.env.ANDROID_HOME or vim.fn.expand("~/Library/Android/sdk")
  return {
    import = { gradle = { enabled = false } },
    project = {
      sourcePaths = sources,
      referencedLibraries = {
        sdk .. "/platforms/android-" .. compile_sdk .. "/android.jar",
        "**/build/intermediates/compile_*r_class_jar/debug/**/R.jar",
      },
    },
  }
end

return {
  {
    "mfussenegger/nvim-jdtls",
    -- Deep-merge Java settings so LazyVim's jdtls defaults are preserved.
    opts = function(_, opts)
      -- jdtls needs Java 21+ to start, but the shell JAVA_HOME is Java 17 for Gradle 7.x.
      table.insert(opts.cmd, "--java-executable=" .. jdk25 .. "/bin/java")
      opts.settings = vim.tbl_deep_extend("force", opts.settings or {}, {
        java = {
          -- Gradle 7.x requires Java <= 17.
          import = { gradle = { java = { home = jdk17 } } },
          -- Advertise available JDK runtimes so jdtls can compile sources
          -- with the correct language level per project.
          configuration = {
            runtimes = {
              { name = "JavaSE-17", path = jdk17 },
              { name = "JavaSE-25", path = jdk25, default = true },
            },
          },
        },
      })
      opts.jdtls = function(config)
        local android = config.root_dir and android_settings(config.root_dir)
        if android then
          config.settings = vim.tbl_deep_extend("force", config.settings, { java = android })
          -- jdtls creates the folder project that applies sourcePaths only from a trigger file.
          config.init_options.triggerFiles = { vim.uri_from_bufnr(0) }
        end
        -- jdtls reads import and project settings only from initializationOptions at startup.
        config.init_options.settings = config.settings
        return config
      end
    end,
  },
}
