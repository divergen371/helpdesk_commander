defmodule HelpdeskCommander.Attachments.StorageTest do
  use ExUnit.Case, async: false

  alias HelpdeskCommander.Attachments.Storage

  @key "1/2/0123456789abcdef0123456789abcdef"

  setup do
    previous = Application.get_env(:helpdesk_commander, :attachment_root)
    root = Path.join(System.tmp_dir!(), "hc_storage_test_#{System.unique_integer([:positive])}")
    Application.put_env(:helpdesk_commander, :attachment_root, root)

    on_exit(fn ->
      File.rm_rf!(root)

      if previous do
        Application.put_env(:helpdesk_commander, :attachment_root, previous)
      else
        Application.delete_env(:helpdesk_commander, :attachment_root)
      end
    end)

    :ok
  end

  test "demote returns :ok when the entity is already in quarantine" do
    quarantine = Storage.path(:quarantine, @key)
    File.mkdir_p!(Path.dirname(quarantine))
    File.write!(quarantine, "x")

    assert Storage.demote(@key) == :ok
    assert File.exists?(quarantine)
  end

  test "demote moves the entity from clean to quarantine" do
    clean = Storage.path(:clean, @key)
    File.mkdir_p!(Path.dirname(clean))
    File.write!(clean, "x")

    assert Storage.demote(@key) == :ok
    refute File.exists?(clean)
    assert File.exists?(Storage.path(:quarantine, @key))
  end
end
