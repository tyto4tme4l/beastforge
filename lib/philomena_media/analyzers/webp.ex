defmodule PhilomenaMedia.Analyzers.Webp do
  @moduledoc false

  alias PhilomenaMedia.Analyzers.Analyzer
  alias PhilomenaMedia.Analyzers.Result
  alias PhilomenaMedia.Remote

  @behaviour Analyzer

  @spec analyze(Path.t()) :: Result.t()
  def analyze(file) do
    stats = stats(file)

    %Result{
      extension: "webp",
      mime_type: "image/webp",
      animated?: stats.animated?,
      duration: stats.duration,
      dimensions: stats.dimensions
    }
  end

  defp stats(file) do
    case Remote.cmd("magick", ["identify", "-format", "%W %H %n %T\n", file]) do
      {output, 0} ->
        lines =
          output
          |> String.trim()
          |> String.split("\n", trim: true)

        with [first | _] <- lines,
             [w_s, h_s, n_s, _t_s] <- String.split(first),
             {width, ""} <- Integer.parse(w_s),
             {height, ""} <- Integer.parse(h_s),
             {frames, ""} <- Integer.parse(n_s) do
          animated? = frames > 1

          duration =
            if animated? do
              lines
              |> Enum.reduce(0.0, fn line, acc ->
                case String.split(line) do
                  [_, _, _, t_str] ->
                    case Integer.parse(t_str) do
                      {cs, ""} -> acc + cs / 100.0
                      _ -> acc
                    end

                  _ ->
                    acc
                end
              end)
              |> Float.round(2)
            else
              0.0
            end

          %{animated?: animated?, dimensions: {width, height}, duration: duration}
        else
          _ -> %{animated?: false, dimensions: {0, 0}, duration: 0.0}
        end

      _ ->
        %{animated?: false, dimensions: {0, 0}, duration: 0.0}
    end
  end
end
