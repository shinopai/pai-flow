# frozen_string_literal: true

class SearchesController < ApplicationController
  SEARCH_TYPES = %w[projects tasks].freeze

  before_action :authenticate_user!
  before_action :set_team

  def index
    authorize @team, :show?

    @search_type = params[:type].presence || "projects"
    return head :bad_request unless SEARCH_TYPES.include?(@search_type)

    @keyword = params[:keyword].to_s.strip
    load_results
  end

  private

  def set_team
    @team = Team.find(params.expect(:team_id))
  end

  def load_results
    return set_empty_results if @keyword.blank?

    search_results
  end

  def search_results
    case @search_type
    when "projects"
      search_projects
    when "tasks"
      search_tasks
    end
  end

  def search_projects
    projects = Projects::ListService.call(
      team: @team,
      filters: { keyword: @keyword }
    )

    prepare_project_pagination(projects)
    @results = projects
               .limit(@per_page)
               .offset((@current_page - 1) * @per_page)
  end

  def prepare_project_pagination(projects)
    set_pagination(
      total_count: projects.count,
      per_page: Projects::ListService::PER_PAGE
    )
  end

  def search_tasks
    @results = Tasks::SearchResultService.call(
      team: @team,
      filters: { keyword: @keyword },
      page: normalized_page
    )

    set_pagination(
      total_count: @results.total_count,
      per_page: Tasks::SearchResultService::PER_PAGE,
      current_page: @results.current_page
    )
  end

  def set_empty_results
    @results = empty_results

    set_pagination(
      total_count: 0,
      per_page: per_page_for_search_type
    )
  end

  def empty_results
    if @search_type == "projects"
      Project.none
    else
      Tasks::SearchResultService.empty_page(page: 1)
    end
  end

  def set_pagination(total_count:, per_page:, current_page: normalized_page)
    @total_count = total_count
    @per_page = per_page
    @total_pages = (@total_count.to_f / @per_page).ceil
    @current_page = @total_pages.zero? ? 1 : current_page
  end

  def per_page_for_search_type
    if @search_type == "projects"
      Projects::ListService::PER_PAGE
    else
      Tasks::SearchResultService::PER_PAGE
    end
  end

  def normalized_page
    page = params[:page].to_s
    return 1 unless page.match?(/\A\d+\z/)

    [page.to_i, 1].max
  end
end
