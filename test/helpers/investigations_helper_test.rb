require "test_helper"
require "ostruct"

class InvestigationsHelperTest < ActionView::TestCase
  include InvestigationsHelper

  test "te translates enum values" do
    assert_equal I18n.t("enums.verdict.supported"), te(:verdict, "supported")
    assert_equal I18n.t("enums.verdict.disputed"), te(:verdict, "disputed")
    assert_equal I18n.t("enums.stance.supports"), te(:stance, "supports")
  end

  test "te falls back to humanized string for unknown values" do
    assert_equal "Unknown thing", te(:verdict, "unknown_thing")
  end

  test "pipeline_step_name translates known steps" do
    assert_equal I18n.t("enums.pipeline_steps.fetch_root_article"), pipeline_step_name("fetch_root_article")
  end

  test "pipeline_step_name strips dynamic suffix" do
    assert_equal I18n.t("enums.pipeline_steps.fetch_root_article"), pipeline_step_name("fetch_root_article:123")
  end

  test "badge_class_for maps statuses to Tailwind classes" do
    assert_includes badge_class_for("completed"), "text-verdict-green"
    assert_includes badge_class_for("supported"), "text-verdict-green"
    assert_includes badge_class_for("failed"), "text-verdict-red"
    assert_includes badge_class_for("disputed"), "text-verdict-red"
    assert_includes badge_class_for("not_checkable"), "text-verdict-slate"
    assert_includes badge_class_for("pending"), "text-verdict-amber"
    assert_includes badge_class_for("mixed"), "text-verdict-amber"
  end

  test "verdict_icon returns correct symbols" do
    assert_equal "&#10003;", verdict_icon("supported")
    assert_equal "&#10007;", verdict_icon("disputed")
    assert_equal "&#8776;", verdict_icon("mixed")
    assert_equal "?", verdict_icon("needs_more_evidence")
    assert_equal "&#8943;", verdict_icon("pending")
  end

  test "score_percent formats as percentage" do
    assert_equal "85%", score_percent(85)
    assert_equal "0%", score_percent(0)
    assert_equal "100%", score_percent(100)
  end

  test "score_bar_width clamps to 100" do
    assert_equal 100, score_bar_width(1.5)
    assert_equal 50, score_bar_width(0.5)
    assert_equal 0, score_bar_width(0)
  end

  test "score_color_class returns Tailwind color class" do
    assert_equal "bg-verdict-green", score_color_class(0.8)
    assert_equal "bg-verdict-amber", score_color_class(0.5)
    assert_equal "bg-verdict-red", score_color_class(0.2)
  end

  test "authority_tier_description returns translated descriptions" do
    assert_includes authority_tier_description("primary"), I18n.t("helpers.authority_tier.primary")
    assert_includes authority_tier_description("unknown"), I18n.t("helpers.authority_tier.unknown")
  end

  test "source_role_description returns translated descriptions" do
    assert_includes source_role_description("news_reporting"), I18n.t("helpers.source_role.news_reporting")
  end

  test "headline_bait_explanation returns level-appropriate text" do
    assert_equal I18n.t("helpers.headline_bait.high"), headline_bait_explanation(0.8)
    assert_equal I18n.t("helpers.headline_bait.moderate"), headline_bait_explanation(0.5)
    assert_equal I18n.t("helpers.headline_bait.low"), headline_bait_explanation(0.2)
    assert_equal I18n.t("helpers.headline_bait.none"), headline_bait_explanation(0.0)
  end

  test "fallacy_severity_badge returns Tailwind badge classes" do
    assert_includes fallacy_severity_badge("high"), "text-verdict-red"
    assert_includes fallacy_severity_badge("medium"), "text-verdict-amber"
    assert_includes fallacy_severity_badge("low"), "text-verdict-slate"
  end

  test "pipeline_step_duration formats seconds" do
    step = OpenStruct.new(started_at: 45.seconds.ago, finished_at: Time.current)
    assert_match(/\d+s/, pipeline_step_duration(step))
  end

  test "pipeline_step_duration formats minutes" do
    step = OpenStruct.new(started_at: 90.seconds.ago, finished_at: Time.current)
    assert_match(/1m \d+s/, pipeline_step_duration(step))
  end

  test "pipeline_step_duration returns nil without started_at" do
    step = OpenStruct.new(started_at: nil, finished_at: nil)
    assert_nil pipeline_step_duration(step)
  end

  test "active_step_name returns running step name" do
    root = Article.create!(url: "https://helper.com/a", normalized_url: "https://helper.com/a", host: "helper.com")
    investigation = Investigation.create!(submitted_url: root.url, normalized_url: root.normalized_url, root_article: root)
    investigation.pipeline_steps.create!(name: "extract_claims", status: :running, started_at: Time.current)

    result = active_step_name(investigation)
    assert_equal I18n.t("enums.pipeline_steps.extract_claims"), result
  end

  test "active_step_name returns nil when no active step" do
    root = Article.create!(url: "https://helper2.com/a", normalized_url: "https://helper2.com/a", host: "helper2.com")
    investigation = Investigation.create!(submitted_url: root.url, normalized_url: root.normalized_url, root_article: root)

    assert_nil active_step_name(investigation)
  end

  # ─── credibility_score ────────────────────────────────────────────────────

  test "credibility_score returns > 0 when all analyzer columns are nil (no analyses run yet)" do
    root = Article.create!(url: "https://cred1.com/a", normalized_url: "https://cred1.com/a", host: "cred1.com")
    inv  = Investigation.create!(submitted_url: root.url, normalized_url: root.normalized_url, root_article: root)

    # All JSON columns are nil — the root cause of the original 0% bug
    assert_nil inv.contextual_gaps
    assert_nil inv.coordinated_narrative
    assert_nil inv.emotional_manipulation
    assert_nil inv.source_misrepresentation
    assert_nil inv.temporal_manipulation
    assert_nil inv.statistical_deception
    assert_nil inv.selective_quotation
    assert_nil inv.authority_laundering
    assert_nil inv.rhetorical_analysis

    score = credibility_score(inv)
    assert_operator score, :>, 0.0, "credibility must not be 0 when no analyses have run"
    assert_in_delta 1.0, score, 0.01, "credibility should be ~100% when no problem signals exist"
  end

  test "credibility_score returns > 0 when contextual_gaps is an empty hash" do
    root = Article.create!(url: "https://cred2.com/a", normalized_url: "https://cred2.com/a", host: "cred2.com")
    inv  = Investigation.create!(submitted_url: root.url, normalized_url: root.normalized_url, root_article: root)
    inv.update_column(:contextual_gaps, {})

    score = credibility_score(inv)
    assert_operator score, :>, 0.0, "empty contextual_gaps must not produce 0% credibility"
  end

  test "credibility_score returns > 0 when contextual_gaps has no completeness_score key" do
    root = Article.create!(url: "https://cred3.com/a", normalized_url: "https://cred3.com/a", host: "cred3.com")
    inv  = Investigation.create!(submitted_url: root.url, normalized_url: root.normalized_url, root_article: root)
    inv.update_column(:contextual_gaps, { "gaps" => [], "summary" => "ok" })

    score = credibility_score(inv)
    assert_operator score, :>, 0.0, "missing completeness_score key must not produce 0% credibility"
  end

  test "credibility_score penalises a low completeness_score legitimately" do
    root = Article.create!(url: "https://cred4.com/a", normalized_url: "https://cred4.com/a", host: "cred4.com")
    inv  = Investigation.create!(submitted_url: root.url, normalized_url: root.normalized_url, root_article: root)
    inv.update_column(:contextual_gaps, { "completeness_score" => 0.0, "gaps" => [], "summary" => "critical gaps" })

    score = credibility_score(inv)
    assert_operator score, :<, 1.0, "low completeness_score should reduce credibility"
  end

  test "credibility_score returns ~100% for a clean investigation with all good scores" do
    root = Article.create!(url: "https://cred5.com/a", normalized_url: "https://cred5.com/a", host: "cred5.com")
    inv  = Investigation.create!(submitted_url: root.url, normalized_url: root.normalized_url, root_article: root)

    inv.update_columns(
      contextual_gaps:        { "completeness_score" => 0.95, "gaps" => [], "summary" => "complete" },
      coordinated_narrative:  { "coordination_score" => 0.02, "summary" => "independent" },
      emotional_manipulation: { "manipulation_score" => 0.05, "summary" => "low" },
      source_misrepresentation: { "misrepresentation_score" => 0.0, "summary" => "accurate" },
      temporal_manipulation:  { "temporal_integrity_score" => 0.98, "summary" => "current" },
      statistical_deception:  { "statistical_integrity_score" => 1.0, "summary" => "sound" },
      selective_quotation:    { "quotation_integrity_score" => 1.0, "summary" => "faithful" },
      authority_laundering:   { "laundering_score" => 0.0, "summary" => "transparent" },
      rhetorical_analysis:    { "narrative_bias_score" => 0.05, "fallacies" => [], "summary" => "neutral" }
    )

    score = credibility_score(inv)
    assert_operator score, :>, 0.85, "clean investigation should produce high credibility"
  end

  test "credibility_score is not influenced by run_fallback returning nil (FALLBACK_DEFAULTS used)" do
    # Simulate what the BatchContentAnalyzer does when a fallback raises:
    # run_fallback returns FALLBACK_DEFAULTS[klass.name] instead of nil.
    # The database columns get safe neutral values, so credibility is unaffected.
    root = Article.create!(url: "https://cred6.com/a", normalized_url: "https://cred6.com/a", host: "cred6.com")
    inv  = Investigation.create!(submitted_url: root.url, normalized_url: root.normalized_url, root_article: root)

    Analyzers::BatchContentAnalyzer::FALLBACK_DEFAULTS.each do |_klass, defaults|
      case defaults
      when ->(d) { d.key?("misrepresentation_score") } then inv.update_column(:source_misrepresentation, defaults)
      when ->(d) { d.key?("temporal_integrity_score") } then inv.update_column(:temporal_manipulation, defaults)
      when ->(d) { d.key?("statistical_integrity_score") } then inv.update_column(:statistical_deception, defaults)
      when ->(d) { d.key?("quotation_integrity_score") } then inv.update_column(:selective_quotation, defaults)
      when ->(d) { d.key?("laundering_score") } then inv.update_column(:authority_laundering, defaults)
      end
    end

    score = credibility_score(inv)
    assert_in_delta 1.0, score, 0.01, "FALLBACK_DEFAULTS must produce neutral (non-zero) credibility"
  end
end
