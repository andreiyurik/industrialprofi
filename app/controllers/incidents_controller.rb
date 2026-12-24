class IncidentsController < ApplicationController
  allow_unauthenticated_access

  def show
    @incident = Incident.find(params[:slug]) or raise ActiveRecord::RecordNotFound
    @investigation = @incident.investigate(params[:steps])
    @lessons = @incident.published_lessons
  end
end
