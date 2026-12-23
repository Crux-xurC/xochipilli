#!/usr/bin/env elixir
Code.require_file("../lib/launch.exs", __DIR__)
Xochipilli.Launch.main("merge", System.argv())
