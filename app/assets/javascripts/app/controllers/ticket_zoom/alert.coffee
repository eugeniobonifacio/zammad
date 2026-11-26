class App.TicketZoomAlert extends App.ControllerObserver
  model: 'Ticket'
  observe:
    state_id: true
    preferences: true
  globalRerender: false

  render: (ticket) =>
    alert = new App.TicketZoomChannel(ticket).channelAlert()

    if not alert
      @html ''
      @el.addClass('hide')
      @changed?()
      return

    element = App.view('ticket_zoom/alert')(alert: alert)

    @html element
    @el.removeClass('hide')

    # The alert may appear, disappear or change its height at any time, the page has to make room for it.
    @changed?()
