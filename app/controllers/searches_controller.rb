class SearchesController < ApplicationController
  allow_unauthenticated_access

  # Live typing sends a request per pause; 60/min is ample for a human and
  # caps what a scripted client can burn. Counter lives in Solid Cache.
  rate_limit to: 60, within: 1.minute, only: :show

  def show
    @query = params[:q].to_s.strip.first(SearchQuery::MAX_LENGTH)
    search = LessonSearch.new(@query)
    @results = search.results
    @understood_as = search.understood_as
    # Calculators live in code, not the FTS index — matching ~20 titles in memory beats
    # indexing them, and they answer a different query kind, so they get their own group.
    meant = @understood_as || @query
    @loose = search.loose? && @results.any?
    @calculators = Calculator.search(meant).presence || Calculator.search(meant, loose: true)
    @terms = GlossaryTerm.search(meant)
    @sources = ResourceLibrary.search(meant)
    @nothing_found = [ @results, @calculators, @terms, @sources ].all?(&:empty?)
    render :palette if turbo_frame_request_id == "palette_results"
  end
end
