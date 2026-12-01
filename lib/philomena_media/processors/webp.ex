defmodule PhilomenaMedia.Processors.Webp do
  @moduledoc false

  alias PhilomenaMedia.Intensities
  alias PhilomenaMedia.Analyzers.Result
  alias PhilomenaMedia.Remote
  alias PhilomenaMedia.Processors.Processor
  alias PhilomenaMedia.Strip
  alias PhilomenaMedia.Processors

  @behaviour Processor

  @skip_animated_sizes [:large, :tall, :medium]

  @spec versions(Processors.version_list()) :: [Processors.version_filename()]
  def versions(sizes) do
    Enum.map(sizes, fn {name, _} -> "#{name}.webp" end)
  end

  @spec process(Result.t(), Path.t(), Processors.version_list()) :: Processors.edit_script()
  def process(analysis, file, versions) do
    animated? = analysis.animated?
    stripped = strip(file, animated?)

    {:ok, intensities} = intensities_for(stripped, animated?)

    scaled =
      if animated? do
        thumb_versions =
          Enum.reject(versions, fn {name, _} -> name in @skip_animated_sizes end)

        if Enum.empty?(thumb_versions) do
          []
        else
          total_frames = get_frame_count(stripped)
          preview_5f = build_5frame_preview(stripped, total_frames)
          Enum.flat_map(thumb_versions, &scale_animated(preview_5f, &1))
        end
      else
        Enum.flat_map(versions, &scale_static(stripped, &1))
      end

    if stripped != file do
      [
        replace_original: stripped,
        intensities: intensities,
        thumbnails: scaled
      ]
    else
      [
        intensities: intensities,
        thumbnails: scaled
      ]
    end
  end

  @spec post_process(Result.t(), Path.t()) :: Processors.edit_script()
  def post_process(_analysis, _file), do: []

  @spec intensities(Result.t(), Path.t()) :: Intensities.t()
  def intensities(analysis, file) do
    {:ok, intensities} = intensities_for(file, analysis.animated?)
    intensities
  end

  defp get_frame_count(file) do
    case Remote.cmd("magick", ["identify", "-format", "%n\n", file]) do
      {output, 0} ->
        output
        |> String.trim()
        |> String.split("\n", trim: true)
        |> List.first()
        |> case do
          nil ->
            1

          str ->
            case Integer.parse(str) do
              {n, ""} -> n
              _ -> 1
            end
        end

      _ ->
        1
    end
  end

  defp intensities_for(file, true = _animated?) do
    preview = Briefly.create!(extname: ".png")
    {_output, 0} = Remote.cmd("magick", [file, "-delete", "1--1", preview])
    Intensities.file(preview)
  end

  defp intensities_for(file, _animated?) do
    preview = Briefly.create!(extname: ".png")
    {_output, 0} = Remote.cmd("magick", [file, preview])
    Intensities.file(preview)
  end

  defp strip(file, true = _animated?), do: file

  defp strip(file, _animated?) do
    if Strip.requires_strip?(file) do
      Strip.strip(file, ".webp")
    else
      file
    end
  end

  # Coalesces ONCE, then picks 5 clean full-canvas frames across the entire timeline
  defp build_5frame_preview(file, total_frames) do
    preview_5f = Briefly.create!(extname: ".webp")
    delete_args = delete_ranges(total_frames, 5)

    args =
      [file, "-coalesce"] ++
        delete_args ++
        [
          "-set",
          "delay",
          "55",
          "-loop",
          "0",
          "-thumbnail",
          "320x240>",
          "-quality",
          "85",
          "-define",
          "webp:method=3",
          preview_5f
        ]

    {_output, 0} = Remote.cmd("magick", args)
    preview_5f
  end

  defp scale_animated(preview_5f, {:small, _dims}) do
    [{:copy, preview_5f, "small.webp"}]
  end

  defp scale_animated(preview_5f, {thumb_name, {width, height}}) do
    scaled = Briefly.create!(extname: ".webp")

    {_output, 0} =
      Remote.cmd("magick", [
        preview_5f,
        "-coalesce",
        "-thumbnail",
        "#{width}x#{height}>",
        "-quality",
        "80",
        "-define",
        "webp:method=3",
        scaled
      ])

    [{:copy, scaled, "#{thumb_name}.webp"}]
  end

  defp scale_static(file, {thumb_name, {width, height}}) do
    scaled = Briefly.create!(extname: ".webp")

    {_output, 0} =
      Remote.cmd("magick", [
        file,
        "-thumbnail",
        "#{width}x#{height}>",
        "-quality",
        "90",
        "-define",
        "webp:method=4",
        scaled
      ])

    [{:copy, scaled, "#{thumb_name}.webp"}]
  end

  defp delete_ranges(total_frames, keep_count) when total_frames > keep_count do
    keep_indices =
      0..(keep_count - 1)
      |> Enum.map(fn i ->
        round(i * (total_frames - 1) / (keep_count - 1))
      end)
      |> Enum.uniq()

    pairs = Enum.zip(keep_indices, tl(keep_indices))

    ranges =
      Enum.flat_map(pairs, fn {start_idx, end_idx} ->
        del_start = start_idx + 1
        del_end = end_idx - 1

        cond do
          del_start > del_end -> []
          del_start == del_end -> ["#{del_start}"]
          true -> ["#{del_start}-#{del_end}"]
        end
      end)

    if ranges == [] do
      []
    else
      ["-delete", Enum.join(ranges, ",")]
    end
  end

  defp delete_ranges(_total_frames, _keep_count), do: []
end
