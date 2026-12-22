class LessonSuggestionsController < ApplicationController
  # Requires an account: identity backs attribution and the trust ladder; signed-out
  # visitors hit the default auth gate, which returns them to the form after signing in.
  rate_limit to: 10, within: 1.hour, only: :create, by: -> { Current.user.id },
             with: -> { return_draft(t("suggestions.rate_limited")) }

  # Caps standing backlog per account — the rate limit throttles velocity, this throttles
  # accumulation. Trusted editors are exempt: they clear the queue, they don't flood it.
  MAX_PENDING_PER_USER = 20

  before_action :ensure_pending_within_cap, only: :create

  def new
    @lesson = Lesson.find_by!(slug: params[:lesson_slug])
    @section = %w[body task description].include?(params[:section]) ? params[:section] : "body"
    @suggestion = LessonSuggestion.new(lesson: @lesson, section: @section)
    @opened_digest = LessonSuggestion.digest(@lesson.section_html(@section))
    prepopulate_rich_body
  end

  def create
    build_suggestion
    @suggestion.capture_base_content(@opened_digest)

    if @suggestion.save
      redirect_to lesson_path(@lesson), notice: I18n.t("flash.suggestion_submitted")
    else
      render :new, status: :unprocessable_entity
    end
  end

  private

  def build_suggestion
    @lesson = Lesson.find_by!(slug: params[:lesson_slug])
    @suggestion = @lesson.lesson_suggestions.new(suggestion_params)
    @suggestion.user = Current.user
    @suggestion.author_name = Current.user.name
    @opened_digest = params[:opened_digest].to_s
    @section = LessonRevision::SECTIONS.include?(@suggestion.section) ? @suggestion.section : "body"
  end

  # Re-renders the form with the author's text: a redirect would throw the work away.
  def return_draft(message)
    build_suggestion
    flash.now[:alert] = message
    render :new, status: :too_many_requests
  end

  def ensure_pending_within_cap
    return if Current.user.can_edit_content?
    return if Current.user.lesson_suggestions.pending.count < MAX_PENDING_PER_USER

    return_draft(t("flash.too_many_pending"))
  end

  def prepopulate_rich_body
    rich_field = :"rich_#{@section}"
    if @lesson.send(rich_field).present?
      @suggestion.rich_body = @lesson.send(rich_field).body
    elsif @lesson.send(@section).present?
      @suggestion.rich_body.body = helpers.editor_html(@lesson.send(@section))
    end
  end

  def suggestion_params
    params.expect(lesson_suggestion: [ :section, :body_markdown, :rich_body, :edit_reason ])
  end
end
