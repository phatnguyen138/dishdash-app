defmodule FoodWheelWeb.CoreComponents do
  use Phoenix.Component

  def flash_group(assigns) do
    ~H"""
    <div id="flash-group" class="fixed top-3 right-3 z-50 space-y-2">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />
    </div>
    """
  end

  attr(:flash, :map, required: true)
  attr(:kind, :atom, values: [:info, :error], required: true)

  def flash(assigns) do
    message = Phoenix.Flash.get(assigns.flash, assigns.kind)
    assigns = assign(assigns, :message, message)

    ~H"""
    <div :if={@message} class={[
      "rounded-lg px-4 py-2 text-sm font-semibold shadow",
      @kind == :info && "bg-emerald-50 text-emerald-700",
      @kind == :error && "bg-rose-50 text-rose-700"
    ]}>
      <%= @message %>
    </div>
    """
  end
end
