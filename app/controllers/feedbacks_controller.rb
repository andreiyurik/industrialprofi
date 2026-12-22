class FeedbacksController < ApplicationController
  rate_limit to: 5, within: 1.hour, only: :create,
             with: -> { redirect_to new_feedback_path, alert: t("auth.rate_limited") }

  def new
    @feedback = Feedback.new(page_url: params[:from].presence)
    # Arriving from the catalog's «предложить профессию» tile: tailors the page and
    # seeds a marker so profession ideas stand out. Still a plain Feedback, no separate model.
    if params[:about] == "error"
      @title = t("feedbacks.error_title")
      @intro = t("feedbacks.error_intro")
      @placeholder = t("feedbacks.error_placeholder")
    elsif params[:about] == "profession"
      @feedback.body = t("feedbacks.profession_prefill")
      @title = t("feedbacks.profession_title")
      @intro = t("feedbacks.profession_intro")
    end
  end

  def create
    @feedback = Current.user.feedbacks.new(feedback_params)

    if @feedback.save
      FeedbackMailer.new_message(@feedback).deliver_later
      redirect_to @feedback.lesson_page? ? @feedback.page_url : dashboard_path, notice: t("feedbacks.sent", email: Current.user.email_address)
    else
      render :new, status: :unprocessable_entity
    end
  end

  private
    def feedback_params
      params.expect(feedback: [ :body, :page_url ])
    end
end
