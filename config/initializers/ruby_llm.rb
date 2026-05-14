if defined?(RubyLLM)
  RubyLLM.configure do |config|
    config.openrouter_api_key = ENV["OPENROUTER_API_KEY"] if ENV["OPENROUTER_API_KEY"].present?
    config.openai_api_key = ENV["OPENAI_API_KEY"] if ENV["OPENAI_API_KEY"].present?
    if ENV["FRANK_INVESTIGATOR_LLM_PROVIDER"] == "openai" && ENV["OLLAMA_BASE_URL"].present?
      config.openai_api_base = ENV["OLLAMA_BASE_URL"]
    end
  end
end
