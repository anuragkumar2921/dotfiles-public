return {
	{
		"folke/snacks.nvim",
		keys = {
			-- <space><space> searches cwd, <space>ff searches the detected root dir
			{ "<leader><space>", LazyVim.pick("files", { root = false }), desc = "Find Files (cwd)" },
			{ "<leader>ff", LazyVim.pick("files"), desc = "Find Files (Root Dir)" },
			{ "<leader>fF", false },
		},
		opts = {
			dashboard = {
				preset = {
					keys = {
						{ icon = " ", key = "s", desc = "Restore Session", section = "session" },
						{ icon = " ", key = "q", desc = "Quit", action = ":qa" },
					},
					header = [[
                                                                                            
					                                                                                
					       ████ ██████           █████      ██                                
					      ███████████             █████                                       Z
					      █████████ ███████████████████ ███   ███████████         Z    
					     █████████  ███    █████████████ █████ ██████████████      z       
					    █████████ ██████████ █████████ █████ █████ ████ █████    z         
					  ███████████ ███    ███ █████████ █████ █████ ████ █████             
					 ██████  █████████████████████ ████ █████ █████ ████ ██████            

					          ]],
				},
			},
			terminal = {
				-- win = {
				-- 	position = "float",
				-- 	border = "rounded",
				-- 	width = 0.6,
				-- 	height = 0.6,
				-- },
			},
			lazygit = {
				win = {
					width = 0.9,
					height = 0.9,
				},
			},
			picker = {
				hidden = true,
				sources = {
					grep = {
						hidden = true,
						ignored = false,
						layout = {
							preset = "default",
							layout = {
								height = 0.6,
								width = 0.7,
								max_width = 120,
							},
						},
					},
					files = {
						layout = {
							preview = false,
							layout = {
								height = 0.6,
								width = 0.4,
								min_width = 80,
							},
						},
						hidden = true,
						ignored = false,
						layout = {
							preset = "default",
							preview = false,
							layout = {
								height = 0.6,
								width = 0.7,
								max_width = 80,
							},
						},
					},
					buffers = {
						layout = {
							preview = false,
							preset = "ivy",
							layout = {
								height = 0.3,
							},
						},
					},
					explorer = {
						hidden = true,
						ignored = true,
						layout = {
							auto_hide = { "input" },
						},
					},
					buffers = {
						layout = {
							preset = "ivy",
							preview = false,
						},
					},
				},
				win = {
					input = {
						keys = {
							["<S-j>"] = { "preview_scroll_down", mode = { "i", "n" } },
							["<S-k>"] = { "preview_scroll_up", mode = { "i", "n" } },
						},
					},
				},
			},
			styles = {
				snacks_image = {
					relative = "editor",
					col = -1,
				},
			},
			image = {
				enabled = true,
				doc = {
					enabled = false,
					inline = false,
					float = true,
					max_width = 80,
					max_height = 40,
				},
			},
		},
		config = function(_, opts)
			require("snacks").setup(opts)
			vim.api.nvim_create_autocmd("FileType", {
				pattern = "markdown",
				callback = function(args)
					if vim.b[args.buf].snacks_image_attached then
						return
					end
					require("snacks").image.doc.attach(args.buf)
				end,
			})
		end,
	},
}
