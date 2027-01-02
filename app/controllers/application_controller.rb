class ApplicationController < ActionController::API
  around_action :controller_monitoring

  def controller_monitoring
    @monitoring_end_status = Log::SUCCESSFUL

    pre_call_monitoring

    begin
      yield
    rescue
      @monitoring_end_status = Log::ERRORED
      raise # make sure we don't swallow the exception
    ensure
      post_call_monitoring
    end
  end

  def pre_call_monitoring
    @log_for_action = Log.new(
      action: action_for_log,
      parameters: {
        params: params # this probably won't work
      },
      status: Log::ATTEMPTED
    )
    @log_for_action.save!

    # hook in Datadog or similar monitoring for for attempted calls
  end

  def post_call_monitoring
    @log_for_action.status = @monitoring_end_status
    @log_for_action.save!

    # hook in Datadog or similar monitoring for successful calls
  end

  def action_for_log
    self.class.to_s + "::" + action_name
  end
end
