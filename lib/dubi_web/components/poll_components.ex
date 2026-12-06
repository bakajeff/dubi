defmodule DubiWeb.PollComponents do
  @moduledoc """
  Function components for rendering polls.
  """
  use DubiWeb, :html

  # Color sets of the share button, swapped by the .CopyToClipboard hook.
  @share_state_classes %{
    idle:
      "border-slate-200 bg-white text-slate-700 hover:bg-slate-50 dark:border-slate-700 dark:bg-slate-950 dark:text-slate-100 dark:hover:bg-slate-800",
    copied:
      "border-emerald-300 bg-emerald-50 text-emerald-700 dark:border-emerald-800 dark:bg-emerald-950 dark:text-emerald-300",
    failed:
      "border-red-300 bg-red-50 text-red-700 dark:border-red-900 dark:bg-red-950 dark:text-red-300"
  }

  @doc """
  Renders the vote distribution of a poll with a share button.
  """
  attr :poll, Dubi.Voting.Poll, required: true

  def poll_results(assigns) do
    total_votes = total_votes(assigns.poll.options)

    assigns =
      assigns
      |> assign(:share_state_classes, @share_state_classes)
      |> assign(:total_votes, total_votes)
      |> assign(:results, results(assigns.poll.options, total_votes))

    ~H"""
    <div id="poll-results" class="space-y-6">
      <%= for result <- @results do %>
        <div class="relative">
          <div class="flex justify-between mb-1 text-sm font-semibold">
            <span class="text-slate-800 dark:text-slate-200">{result.label}</span>
            <span class="text-slate-500 dark:text-slate-400">
              {result.percent}% ({result.votes})
            </span>
          </div>

          <div class="h-3 overflow-hidden rounded-full bg-slate-100 dark:bg-slate-800">
            <div
              class="h-3 rounded-full bg-orange-500 transition-[width] duration-500"
              style={"width: #{result.percent}%"}
            >
            </div>
          </div>
        </div>
      <% end %>

      <div class="border-t border-slate-200 dark:border-slate-800" />

      <p class="mt-4 text-sm text-slate-500 dark:text-slate-400">Total votes: {@total_votes}</p>

      <div class="flex gap-4">
        <button
          type="button"
          id="share-poll"
          class={[
            "inline-flex items-center justify-center gap-2 rounded-md border px-4 py-2 text-sm font-semibold shadow-sm transition focus:outline-none focus:ring-4 focus:ring-orange-500/15",
            @share_state_classes.idle
          ]}
          phx-hook=".CopyToClipboard"
          data-share-link={url(~p"/polls/#{@poll.slug}")}
          data-idle-class={@share_state_classes.idle}
          data-copied-class={@share_state_classes.copied}
          data-failed-class={@share_state_classes.failed}
          aria-live="polite"
        >
          <.icon name="hero-share" class="size-4" />
          <span data-copy-state="idle">Share</span>
          <span data-copy-state="copied" class="hidden">Copied</span>
          <span data-copy-state="failed" class="hidden">Copy failed</span>
        </button>
      </div>
    </div>

    <script :type={Phoenix.LiveView.ColocatedHook} name=".CopyToClipboard">
      // Copies the share link and shows feedback for a moment.
      //
      // Labels and colors are rendered by the server and only toggled here
      // through this.js(), whose changes LiveView reapplies after each patch.
      // That is why the button does not need phx-update="ignore", even though
      // the results around it re-render on every vote.
      const RESET_AFTER_MS = 2000;
      const STATES = ["idle", "copied", "failed"];

      export default {
        mounted() {
          this.el.addEventListener("click", () => this.copy());
        },

        destroyed() {
          clearTimeout(this.resetTimer);
        },

        async copy() {
          try {
            await navigator.clipboard.writeText(this.el.dataset.shareLink);
            this.showState("copied");
          } catch (_error) {
            // The Clipboard API is missing outside secure contexts and may be
            // denied by the browser.
            this.showState("failed");
          }
        },

        showState(state) {
          clearTimeout(this.resetTimer);
          this.applyState(state);
          this.resetTimer = setTimeout(() => this.applyState("idle"), RESET_AFTER_MS);
        },

        applyState(state) {
          const js = this.js();

          this.el.querySelectorAll("[data-copy-state]").forEach((label) => {
            if (label.dataset.copyState === state) {
              js.removeClass(label, "hidden");
            } else {
              js.addClass(label, "hidden");
            }
          });

          // Swap whole color sets instead of stacking them, so the state colors
          // never compete with the idle ones (including their dark: variants).
          js.removeClass(this.el, STATES.flatMap((name) => this.stateClasses(name)));
          js.addClass(this.el, this.stateClasses(state));
        },

        stateClasses(state) {
          return this.el.dataset[`${state}Class`].split(" ");
        },
      };
    </script>
    """
  end

  defp results(options, total_votes) do
    Enum.map(options, fn option ->
      votes = option.votes || 0

      %{
        label: option.label,
        votes: votes,
        percent: percent(votes, total_votes)
      }
    end)
  end

  defp total_votes(options) do
    options
    |> Enum.map(&(&1.votes || 0))
    |> Enum.sum()
  end

  defp percent(votes, total) when total > 0, do: round(votes / total * 100)
  defp percent(_votes, _total), do: 0
end
