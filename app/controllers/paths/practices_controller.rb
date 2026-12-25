class Paths::PracticesController < ApplicationController
  include PathScoped

  allow_unauthenticated_access
  before_action :set_path, :set_progress

  def show
    @saved_only = signed_in? && params[:saved] == "1"

    scope = @path.lessons.practice.publicly_visible.ordered
    scope = scope.where(id: Current.user.lesson_bookmarks.select(:lesson_id)) if @saved_only

    @incidents = Incident.for_path(@path)

    if Current.user.nil?
      last_change = [ scope.maximum(:updated_at), @path.updated_at, @path.courses.maximum(:updated_at) ].compact.max
      fresh_when etag: [ scope.count, last_change, @incidents.map { [ it.slug, it.title, it.tagline ] } ], last_modified: last_change
      return if performed?
    end

    lessons = scope.to_a
    @groups = Lesson::DIFFICULTIES.filter_map do |difficulty|
      tasks = lessons.select { |lesson| lesson.difficulty == difficulty }
      [ difficulty, tasks ] if tasks.any?
    end
    @total_tasks = @path.lessons.practice.publicly_visible.count
    @bookmarked_ids = signed_in? ? Current.user.lesson_bookmarks.pluck(:lesson_id).to_set : Set.new
  end
end
