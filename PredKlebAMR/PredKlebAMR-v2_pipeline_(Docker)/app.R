library(shiny)
library(bslib)
library(shinyWidgets)
library(processx)
library(base64enc)

# --- 1. CONFIGURATION ---
# Set maximum upload size limit to 10 GB
options(shiny.maxRequestSize = 10 * 1024^3)

# Helper function to encode image safely
get_logo_uri <- function(image_path) {
  if (file.exists(image_path)) {
    encoded <- base64encode(image_path)
    ext <- tools::file_ext(image_path)
    return(paste0("data:image/", ext, ";base64,", encoded))
  } else if (file.exists(file.path("www", image_path))) {
    encoded <- base64encode(file.path("www", image_path))
    ext <- tools::file_ext(image_path)
    return(paste0("data:image/", ext, ";base64,", encoded))
  } else {
    return("logo.png")
  }
}

# --- 2. CUSTOM DELUXE DARK & GOLD CSS ---
deluxe_theme_css <- "
  body {
    background-color: #121212 !important;
    color: #e0e0e0 !important;
    font-family: 'Segoe UI', Roboto, Helvetica, Arial, sans-serif;
  }
  
  .sidebar {
    background-color: #1a1a1a !important;
    border-right: 1px solid #d4af37 !important;
  }
  
  .card {
    background-color: #1c1c1e !important;
    border: 1px solid #333333 !important;
    border-top: 2px solid #d4af37 !important;
    border-radius: 12px !important;
    box-shadow: 0 8px 24px rgba(0, 0, 0, 0.5) !important;
  }
  
  .card-header {
    background-color: #252528 !important;
    color: #d4af37 !important;
    font-weight: 600;
    letter-spacing: 1px;
    border-bottom: 1px solid #333333 !important;
  }
  
  .btn-gold {
    background: linear-gradient(135deg, #d4af37 0%, #aa7c11 100%) !important;
    color: #000000 !important;
    font-weight: bold !important;
    border: none !important;
    border-radius: 6px !important;
    padding: 10px;
    transition: all 0.3s ease !important;
  }
  
  .btn-gold:hover {
    background: linear-gradient(135deg, #f3e5ab 0%, #d4af37 100%) !important;
    box-shadow: 0 0 15px rgba(212, 175, 55, 0.6) !important;
    transform: translateY(-1px);
  }
  
  .progress {
    background-color: #2a2a2a !important;
    border-radius: 10px !important;
    height: 22px !important;
    border: 1px solid #444444;
  }
  
  .progress-bar {
    background: linear-gradient(90deg, #b8860b 0%, #d4af37 50%, #f3e5ab 100%) !important;
    color: #000000 !important;
    font-weight: bold;
    box-shadow: 0 0 10px rgba(212, 175, 55, 0.8);
  }
  
  pre#console_log {
    background-color: #0a0a0a !important;
    color: #00ffcc !important;
    border: 1px solid #d4af37 !important;
    border-radius: 8px !important;
    padding: 15px;
    font-family: 'Courier New', Courier, monospace;
    max-height: 380px;
  }
  
  .nav-tabs .nav-link {
    color: #aaaaaa !important;
    border: none !important;
  }
  
  .nav-tabs .nav-link.active {
    color: #d4af37 !important;
    background-color: transparent !important;
    border-bottom: 2px solid #d4af37 !important;
    font-weight: bold;
  }

  /* Deluxe Pop-up Modal Styling */
  .modal-content {
    background-color: #1c1c1e !important;
    border: 2px solid #d4af37 !important;
    border-radius: 12px !important;
    color: #e0e0e0 !important;
    box-shadow: 0 10px 30px rgba(0, 0, 0, 0.8) !important;
  }
  
  .modal-header {
    border-bottom: 1px solid #333333 !important;
    color: #d4af37 !important;
  }
  
  .modal-footer {
    border-top: 1px solid #333333 !important;
  }
"

# --- 3. UI LAYOUT ---
ui <- page_sidebar(
  theme = bs_theme(bootswatch = "darkly"),
  
  tags$head(
    tags$style(HTML(deluxe_theme_css))
  ),
  
  title = NULL,
  
  sidebar = sidebar(
    width = 340,
    div(
      style = "text-align: center; padding: 10px 0 20px 0;",
      tags$img(
        src = get_logo_uri("logo.png"),
        alt = "PREDKLEBAMR Logo",
        style = "max-width: 100%; height: auto; filter: drop-shadow(0px 4px 8px rgba(0,0,0,0.8));"
      )
    ),
    
    h5("Metagenome Input", style = "color: #d4af37; font-weight: 600;"),
    hr(style = "border-color: #333;"),
    
    fileInput(
      inputId = "fastq_file",
      label = "Upload Raw FASTQ (.fastq / .gz):",
      accept = c(".fastq", ".fq", ".gz", ".fastq.gz"),
      multiple = FALSE
    ),
    
    actionButton(
      inputId = "run_btn",
      label = "START EDGE NODE PIPELINE",
      class = "btn-gold w-100",
      icon = icon("rocket")
    )
  ),
  
  layout_columns(
    fill = FALSE,
    
    card(
      card_header("PIPELINE EXECUTION MONITOR"),
      div(
        style = "padding: 10px 0;",
        progressBar(
          id = "pipeline_progress",
          value = 0,
          total = 100,
          status = "warning",
          display_pct = TRUE,
          striped = TRUE,
          title = "Awaiting input file..."
        )
      ),
      div(
        style = "display: flex; justify-content: space-between; align-items: center; margin-top: 5px;",
        span("Current System Status:", style = "color: #aaaaaa;"),
        uiOutput("status_badge")
      )
    ),
    
    navset_card_tab(
      nav_panel(
        title = "Workflow Overview",
        icon = icon("circle-info"),
        div(
          style = "padding: 10px;",
          h4("Local Edge Compute Pipeline", style = "color: #d4af37;"),
          p("This desktop environment handles localized processing for Oxford Nanopore reads:"),
          tags$ol(
            style = "line-height: 1.8;",
            tags$li(span("Quality Control:", style = "color: #f3e5ab;"), " Filter reads with Chopper (Q >= 10, len >= 500)"),
            tags$li(span("Host Depletion:", style = "color: #f3e5ab;"), " Align & subtract human host reads via Minimap2 + Samtools"),
            tags$li(span("Adaptive Sub-sampling:", style = "color: #f3e5ab;"), " Sub-sample to 2M reads with Seqtk if required"),
            tags$li(span("Taxonomic Profiling:", style = "color: #f3e5ab;"), " Extract Klebsiella reads via Kraken2 (TaxID 573)"),
            tags$li(span("De Novo Assembly:", style = "color: #f3e5ab;"), " Assemble genome target using Raven")
          ),
          hr(style = "border-color: #333;"),
          p(
            icon("globe"), 
            " Upon execution completion, your default browser will automatically launch to hand off the FASTA output to the PredKlebAMR Cloud Dashboard.",
            style = "color: #888888; font-style: italic;"
          )
        )
      ),
      nav_panel(
        title = "Live Terminal Console",
        icon = icon("terminal"),
        verbatimTextOutput("console_log")
      )
    )
  )
)

# ---4.SERVER LOGIC ---
server <- function(input, output, session) {
  
  rv <- reactiveValues(
    process = NULL,
    running = FALSE,
    log_lines = character(0),
    current_stage = "Idle",
    progress_pct = 0
  )
  
  # 1. Pop-up Modal when file upload finishes
  observeEvent(input$fastq_file, {
    req(input$fastq_file)
    
    raw_bytes <- input$fastq_file$size
    if (raw_bytes >= 1024^3) {
      formatted_size <- paste(round(raw_bytes / (1024^3), 2), "GB")
    } else {
      formatted_size <- paste(round(raw_bytes / (1024^2), 2), "MB")
    }
    
    showModal(modalDialog(
      title = div(
        style = "display: flex; align-items: center; gap: 10px;",
        icon("circle-check", style = "color: #d4af37; font-size: 1.5rem;"),
        span("FASTQ Upload Complete", style = "color: #d4af37; font-weight: bold; font-size: 1.2rem;")
      ),
      div(
        style = "padding: 10px 0;",
        p("Your metagenomic FASTQ file has been successfully uploaded and staged for processing."),
        tags$ul(
          style = "line-height: 1.8; color: #f3e5ab;",
          tags$li(paste("File Name:", input$fastq_file$name)),
          tags$li(paste("File Size:", formatted_size))
        ),
        p("Click ", tags$b("START EDGE NODE PIPELINE"), " to begin execution.", style = "color: #888; font-style: italic;")
      ),
      footer = modalButton("Got it", icon = icon("check")),
      easyClose = TRUE,
      fade = TRUE
    ))
  })
  
  # 2. Pipeline Execution Trigger
  # Universal Pipeline Execution Listener
  observeEvent(input$run_btn, {
    req(input$fastq_file)
    
    script_path <- "./edge_node.sh"
    
    if (!file.exists(script_path)) {
      showModal(modalDialog(
        title = span("Script Not Found", style = "color: #ff4d4d; font-weight: bold;"),
        p("Could not locate edge_node.sh in working directory:"),
        tags$code(getwd()),
        footer = modalButton("Close"),
        easyClose = TRUE
      ))
      return()
    }
    
    raw_input_path <- normalizePath(input$fastq_file$datapath, winslash = "/", mustWork = FALSE)
    
    # OS-Specific Process Invocation
    if (.Platform$OS.type == "windows") {
      # Translate Windows path (e.g. C:/Users/...) to WSL format using wslpath
      drive_letter <- tolower(sub("^([A-Za-z]):.*", "\\1", raw_input_path))
      path_body <- sub("^[A-Za-z]:", "", raw_input_path)
      wsl_input_path <- paste0("/mnt/", drive_letter, path_body)
      
      cmd <- "wsl.exe"
      cmd_args <- c("bash", "-c", paste("bash ./edge_node.sh", shQuote(wsl_input_path)))
      env_mode <- "WSL Subsystem"
    } else {
      # Native execution on macOS / Linux
      cmd <- "bash"
      cmd_args <- c(script_path, raw_input_path)
      env_mode <- "Native Unix Shell"
    }
    
    rv$running <- TRUE
    rv$log_lines <- c("=======================================================",
                      paste("🚀 INITIALIZING PREDKLEBAMR EDGE NODE (", env_mode, ")", sep = ""),
                      paste("Input File:", input$fastq_file$name),
                      "=======================================================")
    rv$progress_pct <- 0
    rv$current_stage <- "Starting execution..."
    
    tryCatch({
      rv$process <- processx::process$new(
        command = cmd,
        args = cmd_args,
        stdout = "|",
        stderr = "|"
      )
      
      updateProgressBar(
        session = session,
        id = "pipeline_progress",
        value = 5,
        title = "Initializing execution environment..."
      )
    }, error = function(e) {
      rv$running <- FALSE
      rv$current_stage <- "Process Spawn Error"
      rv$log_lines <- c(rv$log_lines, paste("❌ ERROR spawning process:", e$message))
    })
  })
  
  # 3. Polling Observer Loop
  observe({
    req(rv$running, rv$process)
    invalidateLater(1000, session)
    
    if (rv$process$is_alive()) {
      # Read standard output lines
      out_lines <- rv$process$read_output_lines()
      # Read standard error lines
      err_lines <- rv$process$read_error_lines()
      
      new_lines <- c(out_lines, err_lines)
      
      if (length(new_lines) > 0) {
        rv$log_lines <- c(rv$log_lines, new_lines)
        
        # Parse progress tags from incoming output
        for (line in new_lines) {
          if (grepl("^PROGRESS:", line)) {
            parts <- unlist(strsplit(line, ":"))
            pct <- as.numeric(parts[2])
            stage_desc <- parts[3]
            
            rv$progress_pct <- pct
            rv$current_stage <- stage_desc
            
            updateProgressBar(
              session = session,
              id = "pipeline_progress",
              value = pct,
              title = stage_desc
            )
          }
        }
      }
    } else {
      # Handle process termination
      rv$running <- FALSE
      exit_code <- rv$process$get_exit_status()
      
      # Final sweep of any remaining unread output
      final_out <- rv$process$read_output_lines()
      final_err <- rv$process$read_error_lines()
      final_lines <- c(final_out, final_err)
      
      if (length(final_lines) > 0) {
        rv$log_lines <- c(rv$log_lines, final_lines)
      }
      
      if (!is.null(exit_code) && exit_code == 0) {
        rv$current_stage <- "Completed Successfully"
        updateProgressBar(
          session = session,
          id = "pipeline_progress",
          value = 100,
          status = "success",
          title = "Complete! Launching Cloud Dashboard..."
        )
      } else {
        rv$current_stage <- "Pipeline Error"
        updateProgressBar(
          session = session,
          id = "pipeline_progress",
          value = rv$progress_pct,
          status = "danger",
          title = paste("Failed with exit code:", exit_code)
        )
      }
    }
  })
  
  # Status Badge Renderer
  output$status_badge <- renderUI({
    if (rv$current_stage == "Completed Successfully") {
      span(class = "badge bg-success p-2", style = "font-size: 0.9rem;", "FINISHED - OPENING BROWSER")
    } else if (rv$running) {
      span(class = "badge p-2", style = "background-color: #d4af37; color: #000; font-size: 0.9rem; font-weight: bold;", 
           paste("ACTIVE:", toupper(rv$current_stage)))
    } else if (grepl("Error", rv$current_stage)) {
      span(class = "badge bg-danger p-2", style = "font-size: 0.9rem;", "EXECUTION ERROR")
    } else {
      span(class = "badge bg-secondary p-2", style = "font-size: 0.9rem;", "READY FOR FILE")
    }
  })
  
  output$console_log <- renderText({
    paste(rv$log_lines, collapse = "\n")
  })
}

shinyApp(ui, server)