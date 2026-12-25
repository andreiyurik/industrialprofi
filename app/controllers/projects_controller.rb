class ProjectsController < ApplicationController
  allow_unauthenticated_access

  def index
    @focus_path = signed_in? ? Current.user.focus_path : nil
    @paths = Path.in_catalog.localized
                 .joins(:lessons).merge(Lesson.practice.publicly_visible).distinct.order(:position)

    if (selected_path = @paths.find { |path| path.slug == params[:path] })
      return redirect_to path_practice_path(selected_path, saved: params[:saved].presence), status: :moved_permanently
    end

    @selected_difficulty = params[:difficulty].presence_in(Lesson::DIFFICULTIES)
    @saved_only = signed_in? && params[:saved] == "1"

    scope = Lesson.practice.publicly_visible.joins(:path)
                  .merge(Path.in_catalog.localized)
                  .includes(:path)
    scope = scope.where(difficulty: @selected_difficulty) if @selected_difficulty
    scope = scope.where(id: Current.user.lesson_bookmarks.select(:lesson_id)) if @saved_only

    @callouts = @selected_difficulty || @saved_only ? [] : Incident.by_profession.sort_by { |path, _| path == @focus_path ? 0 : 1 }

    if Current.user.nil?
      last_change = [ scope.maximum(:updated_at), @paths.maximum(:updated_at), Course.where(path_id: @paths.select(:id)).maximum(:updated_at) ].compact.max
      fresh_when etag: [ scope.count, last_change, @callouts.map { |path, incidents| [ path.title, incidents.map { [ it.slug, it.title, it.tagline ] } ] } ], last_modified: last_change
      return if performed?
    end

    @lessons_by_path = scope.group_by(&:path)
                            .sort_by { |path, _| [ path == @focus_path ? 0 : 1, path.position ] }
                            .map { |path, lessons| [ path, lessons.sort_by(&:position) ] }
    @found_count = @lessons_by_path.sum { |_, lessons| lessons.size }
    @total_tasks = Lesson.practice.publicly_visible.joins(:path).merge(Path.in_catalog.localized).count
    @completed_ids = signed_in? ? Current.user.lesson_completions.pluck(:lesson_id).to_set : Set.new
    @bookmarked_ids = signed_in? ? Current.user.lesson_bookmarks.pluck(:lesson_id).to_set : Set.new
  end
end
