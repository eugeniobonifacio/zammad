class App.TicketZoomAlert extends App.ControllerObserver
  model: 'Ticket'
  observe:
    state_id: true
    preferences: true
  globalRerender: false

  events:
    'click .js-alertAction': 'performAction'

  render: (ticket) =>
    @ticket = ticket

    alert = new App.TicketZoomChannel(ticket).channelAlert()

    # Actions change the ticket, they are only offered to agents who may do so.
    if alert?.action and (ticket.currentView() isnt 'agent' or not ticket.editable())
      alert = _.omit(alert, 'action')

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

  performAction: (e) =>
    e.preventDefault()

    return if $(e.currentTarget).data('action') isnt 'whatsapp-template'

    new App.TicketWhatsappTemplate(
      ticket:    @ticket
      container: @el.closest('.content')
    )
