### PREPARATION
#library
library(shinyjs)
library(dplyr)
library(leaflet)
library(sf)
library(DT)
library(scales)

# load data
zone_data <- read.csv('taxi_zone_hour_analysis.csv')
taxi_zones <- st_read("taxi_zones/taxi_zones.shp", quiet = TRUE) 
taxi_zones <- st_transform(taxi_zones, crs = 4326) #standard lat/lng

# match data format
zone_data$zone_clean <- tolower(trimws(as.character(zone_data$PU_Zone)))
taxi_zones$zone_clean <- tolower(trimws(as.character(taxi_zones$zone)))

# combine dataset with taxi zone file
map_data <- left_join(taxi_zones, zone_data, by = "zone_clean")

# function to show emoji on map
makeEmojiIcon <- function(emoji, size = 85) {
  svg <- paste0(
    "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 100 100'>",
    "<text x='0' y='95' font-size='85'>", emoji, "</text>",
    "</svg>"
  )
  
  makeIcon(
    iconUrl = paste0("data:image/svg+xml;charset=UTF-8,", URLencode(svg)),
    iconWidth = 35,
    iconHeight = 35
  )
}

### UI PART
ui <- fluidPage(
  useShinyjs(),
  titlePanel("Sarah’s Smartshift"),
  tags$head(
    tags$style(HTML("body { margin: 20px; font-family: Arial, sans-serif; }
      .legend-box { background-color: white; padding: 10px; border-radius: 5px; box-shadow: 0 2px 5px rgba(0,0,0,0.2); border: 1px solid #ddd; }
        .warning-box { background-color: #fff3cd; padding: 10px; border-radius: 5px; border: 1px solid #ffeaa7; margin-top: 10px; color: #856404; }
            "))
  ),
  
  # the date&time selection part at the left
  sidebarLayout( 
    sidebarPanel(
      width = 3,
      h4("Select Time"),
      selectInput("day", "Day:",
                  choices = c("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"),
                  selected = "Monday"),
      uiOutput("recommended_hours_ui"),
      uiOutput("hour_slider_ui"),
      hr(),
      actionButton("locate", "📍 Find My Location", style = "width: 100%;"), 
      
      # explaining the color meaning
      h4("Zone Colors"),
      div(class = "legend-box",
        div(style="display:flex; align-items:center; margin:5px 0;", 
            div(style="width:20px;height:20px;background-color:green;margin-right:10px;border:1px solid #333;"), 
            "Green: Go here (Top Pick Areas)"),
        div(style="display:flex; align-items:center; margin:5px 0;", 
            div(style="width:20px;height:20px;background-color:yellow;margin-right:10px;border:1px solid #333;"), 
            "Yellow: Unlikely, but worth it (Fast Trip Areas)"),
        div(style="display:flex; align-items:center; margin:5px 0;", 
            div(style="width:20px;height:20px;background-color:orange;margin-right:10px;border:1px solid #333;"), 
            "Orange: Likely, but not worth it (Busy Pickup Areas)"),
        div(style="display:flex; align-items:center; margin:5px 0;", 
            div(style="width:20px;height:20px;background-color:red;margin-right:10px;border:1px solid #333;"), 
            "Red: Don't stay here too long (Low Opportunity Areas: lighter color represent less demand)"),
        div(style="display:flex; align-items:center; margin:5px 0;", 
            div(style="width:20px;height:20px;background-color:purple;margin-right:10px;border:1px solid #333;"), 
            "Purple: Avoid, danger! (Dangerous Areas)")),
      hr(),
      verbatimTextOutput("location_status"),
      
      # show distance according to different situation
      uiOutput("school_distance_ui"),
      uiOutput("home_distance_ui")
    ),
  
    mainPanel(
      width = 9,
      div(style = "height: 600px; border: 1px solid #ddd;", leafletOutput("map", height = "100%")),
      br(),
      DTOutput("table")
    )
  )
)

### SERVER
server <- function(input, output, session) {
  
  ## HOURS ##
  # working hours for each day
  day_hours <- list(
    "Monday" = 8:14,
    "Tuesday" = 8:14, 
    "Wednesday" = 8:14,
    "Thursday" = 5:21,
    "Friday" = 5:21,
    "Saturday" = 0:23
  )
  
  # recommended working hours for Thu–Sat
  recommended_hours <- list(
    "Thursday" = "11:00 - 20:00",
    "Friday"   = "10:00 - 19:00",
    "Saturday" = "12:00 - 23:00"
  )
  
  # render recommended hours UI
  output$recommended_hours_ui <- renderUI({
    day <- input$day
    if(day %in% names(recommended_hours)){
      div(class="warning-box",
          strong("💡 Recommended Working Hours:"),
          tags$br(),
          recommended_hours[[day]]
      )
    } else {
      return(NULL) # return nothing for Mon to Wed
    }
  })
  
  #slider to show depend on different day
  output$hour_slider_ui <- renderUI({
    day <- input$day
    hours <- day_hours[[day]]
    sliderInput("hour", "Hour:", min = min(hours), max = max(hours), value = hours[1], step = 1, ticks = FALSE, pre = "Hour: ")
  })
  
  show_school_info <- reactive({
    input$day %in% c("Monday", "Tuesday", "Wednesday") &&
      !is.null(input$hour) &&
      input$hour >= 13
  })
  show_home_info <- reactive({
    input$day %in% c("Thursday", "Friday", "Saturday")
  })
  
  ## DISTANCE/LOCATION ##
  #distance to school
  output$school_distance_ui <- renderUI({
    if (!show_school_info()) {
      return(NULL)  
    }
    tagList(
      hr(),
      h4("Distance to School"),
      textOutput("school_distance")
    )
  })
  
  # distance to home
  output$home_distance_ui <- renderUI({
    if (!show_home_info()) {
      return(NULL) 
    }
    tagList(
      hr(),
      h4("Distance to Home"),
      textOutput("home_distance")
    )
  })
  
  # show location status
  output$location_status <- renderPrint({
    if(!is.null(input$user_lat) && !is.null(input$user_lng)) {
      cat("📍 Location found!\n")
      cat("Latitude:", input$user_lat, "\n")
      cat("Longitude:", input$user_lng, "\n")
    } else {
      cat("Click 'Find My Location' to get started")
    }
  })
  
  # calculate distance from user to school & home
  user_point <- reactive({
    req(input$user_lat, input$user_lng)
    st_sfc(st_point(c(input$user_lng, input$user_lat)), crs=4326)
  })
  output$school_distance <- renderText({
    req(user_point())
    dist <- as.numeric(st_distance(user_point(), st_sfc(st_point(c(-73.977852, 40.781054)), crs=4326)))
    paste0("🏫 ", round(dist/1000, 2), " km from your current location")
  })
  output$home_distance <- renderText({
    req(user_point())
    dist <- as.numeric(st_distance(user_point(), st_sfc(st_point(c(-73.936232, 40.762797)), crs=4326)))
    paste0("🏡 ", round(dist/1000, 2), " km from your current location")
  })
  
  # Run JavaScript to get location
  observeEvent(input$locate, {
    shinyjs::runjs("
    if (navigator.geolocation) {
      navigator.geolocation.getCurrentPosition(function(position) {
        Shiny.setInputValue('user_lat', position.coords.latitude, {priority: 'event'});
        Shiny.setInputValue('user_lng', position.coords.longitude, {priority: 'event'});
        Shiny.setInputValue('user_acc', position.coords.accuracy, {priority: 'event'});
      });
    }
  ")
  })
  
  observeEvent(input$user_lat, {
    req(input$user_lat, input$user_lng)
  })
  
  ### TOP 3 RECOMMEND AREAS ###
  # Get top zones within selected color
  get_zones_by_color <- function(zones, zones_centroids, distances, color, sort_by = "trip_count") {
    zones_list <- list()
    for(i in 1:nrow(zones)) {
      if(!is.na(zones$zone_color[i]) && 
         zones$zone_color[i] == color && #keep only the chosen color zone
         distances[i] <= 5000) {
        if(sort_by == "trip_count" && !is.na(zones$trip_count[i])) { # 3 zones except orange
          zones_list[[length(zones_list) + 1]] <- data.frame(
            zone_name = zones$zone[i],
            value = zones$trip_count[i],
            lng = st_coordinates(zones_centroids[i,])[1],
            lat = st_coordinates(zones_centroids[i,])[2],
            distance_m = round(distances[i], 0),
            zone_color = zones$zone_color[i],
            sort_by = sort_by,
            stringsAsFactors = FALSE
          )
        } else if(sort_by == "avg_efficiency" && !is.na(zones$avg_efficiency[i])) { #orange coloring
          zones_list[[length(zones_list) + 1]] <- data.frame(
            zone_name = zones$zone[i],
            value = zones$avg_efficiency[i],
            lng = st_coordinates(zones_centroids[i,])[1],
            lat = st_coordinates(zones_centroids[i,])[2],
            distance_m = round(distances[i], 0),
            zone_color = zones$zone_color[i],
            sort_by = sort_by,
            stringsAsFactors = FALSE
          )
        }
      }
    }
    
    if(length(zones_list) == 0){
      return(NULL)}
    zones_nearby <- do.call(rbind, zones_list) # all saved zones that meet the requirement
    zones_nearby <- zones_nearby[order(-zones_nearby$value), ]
    return(zones_nearby)
  }
  
  # choose top 3 area following coloring logic guideline
  recommended_zones <- reactive({
    req(input$user_lat, input$user_lng)
    req(filtered_zones())
    zones <- filtered_zones()
    
    # create user location point as sf object
    user_point <- st_sfc(st_point(c(input$user_lng, input$user_lat)), crs = 4326)
    
    # calculate distances
    zones_centroids <- st_centroid(zones)
    distances <- st_distance(user_point, zones_centroids) %>% as.numeric()
    
    # orange (high demand) sort by efficiency, other 3 sort by demand
    zone_priority <- list(
      list(color="green", sort_by="trip_count", label="1 - Green Zone"),
      list(color="yellow", sort_by="trip_count", label="2 - Yellow Zone"),
      list(color="orange", sort_by="avg_efficiency", label="3 - Orange Zone"),
      list(color="red", sort_by="trip_count", label="4 - Red Zone")
    )
    
    # run select recomend area code and stop after have 3 area
    all_selected_zones <- list()
    total_selected <- 0
    for (p in zone_priority) {
      if(total_selected >= 3) break
      zones_filtered <- get_zones_by_color(zones, zones_centroids, distances, p$color, p$sort_by)
      if(!is.null(zones_filtered)) {
        needed <- min(3 - total_selected, nrow(zones_filtered)) # only need 3 at most
        selected <- zones_filtered[1:needed, ]
        selected$rank <- (total_selected + 1):(total_selected + needed)
        selected$priority <- p$label
        selected$demand_text <- paste("Trips:", format(selected$value, big.mark = ","), "| Distance:", selected$distance_m, "m")
        all_selected_zones[[length(all_selected_zones) + 1]] <- selected
        total_selected <- total_selected + needed
      }
    }
    
    if(length(all_selected_zones) == 0){
      return(NULL)}
    final_selected <- do.call(rbind, all_selected_zones)
    final_selected$display_name <- sapply(final_selected$zone_color, function(color) {
      switch(color,
             "green" = "Green: Top Pick Areas",
             "yellow" = "Yellow: Fast Trip Areas",
             "orange" = "Orange: Busy Pickup Areas",
             "red" = "Red: Low Opportunity Areas",
             color)
    })
    
    final_selected$value_name <- ifelse(final_selected$sort_by == "trip_count", 
                                        paste("Trips:", format(final_selected$value, big.mark = ",")),
                                        paste("Efficiency: $", round(final_selected$value, 2), "/hr"))
    return(final_selected)
  })
  
  # Mark user location on app (run when user click find my locaiotn)
  observeEvent(c(input$user_lat, input$user_lng), {
  
  # handle user location
  req(input$user_lat, input$user_lng)
  leafletProxy("map") %>%
    clearGroup("user_location") %>%
    clearGroup("user_location_radius") %>%
    addCircleMarkers(
      lng = input$user_lng, lat = input$user_lat,
      radius = 6, fillColor = "blue", fillOpacity = 1,
      color = "white", weight = 2,
      popup = "You are here",
      group = "user_location"
    ) %>%
    addCircles(
      lng = input$user_lng, lat = input$user_lat,
      radius = 5000, color = "blue", weight = 2,
      fillOpacity = 0.05, fillColor = "blue",
      group = "user_location_radius",
      options = pathOptions(interactive = FALSE)
    )
  })
  
  observeEvent(list(input$day, input$hour), {
    leafletProxy("map") %>%
      clearGroup("recommended_zones")
  })
  
  # recommended zones markers (📍)
  observeEvent(recommended_zones(), {
    zones_to_show <- recommended_zones()
    
    # Clear existing recommendations first
    leafletProxy("map") %>%
      clearGroup("recommended_zones")
    
    # Only add markers if we have zones to show
    if (!is.null(zones_to_show) && nrow(zones_to_show) > 0) {
      leafletProxy("map") %>%
        addMarkers(
          lng = zones_to_show$lng,
          lat = zones_to_show$lat,
          icon = makeEmojiIcon("📍"),
          popup = paste0("<b>🎯 Recommendation #", zones_to_show$rank, "</b><br>", zones_to_show$demand_text),
          group = "recommended_zones"
        )
    }
  })
  
  filtered_zones <- reactive({
    req(input$day, input$hour)
    
    hour_data <- zone_data %>%
      filter(tolower(pickup_day_name) == tolower(input$day),
             as.numeric(pickup_hour) == as.numeric(input$hour)) %>%
      mutate(zone_clean = tolower(trimws(as.character(PU_Zone))),
             zone_color = tolower(trimws(as.character(zone_color))))
    
    result <- taxi_zones %>% left_join(hour_data, by = "zone_clean")
    
    # Purple zones after 8 PM
    special_zones <- c("brownsville","east harlem","hunts point","mott haven/port morris", "bedford", "east new york", "fordham", "tremont", "jamaica")
    if (as.numeric(input$hour) >= 20) {
      result$zone_color[grepl(paste(special_zones, collapse="|"), tolower(result$zone))] <- "purple"
    }
    
    return(result)
  })
  
  output$map <- renderLeaflet({
    
    # school and home icon
    home_icon <- makeEmojiIcon("🏡")
    school_icon <- makeEmojiIcon("🏫")
    
    leaflet() %>% 
      addProviderTiles(providers$CartoDB.PositronNoLabels) %>% 
      setView(lng = -73.9712, lat = 40.7831, zoom = 11) %>%
      
      # 🏡 Add Home
      addMarkers(
        lng = -73.936232,
        lat = 40.762797,
        icon = home_icon,
        popup = "<b>🏡 Home</b>",
        group = "fixed_locations"
      ) %>%
      
      # 🏫 Add School
      addMarkers(
        lng = -73.977852,
        lat = 40.781054,
        icon = school_icon,
        popup = "<b>🏫 School</b>",
        group = "fixed_locations"
      )
  })
  
  ### MAP run when app open or day&time get change
  observe({
      req(input$day, input$hour)
      
      zones <- filtered_zones()
      if (is.null(zones) || nrow(zones) == 0) { 
        return() 
      }
      
      # Fill colors
      zones$fill_col <- NA
      zones$fill_col[zones$zone_color == "green"] <- "#2ca02c"
      zones$fill_col[zones$zone_color == "yellow"] <- "#f7d94c"
      zones$fill_col[zones$zone_color == "orange"] <- "#ff8c42"
      zones$fill_col[zones$zone_color == "purple"] <- "#800080"
      zones$fill_col[is.na(zones$zone_color)] <- "#D3D3D3"
      
      # Red gradient based on trip_count (only among red zones)
      red_zones <- zones$zone_color == "red" & !is.na(zones$trip_count)
      if(any(red_zones)) {
        trips <- zones$trip_count[red_zones]
        norm <- (trips - min(trips, na.rm = TRUE)) / (max(trips, na.rm = TRUE) - min(trips, na.rm = TRUE) + 1e-9)
        color_palette <- colour_ramp(c("#FFB5B5", "#AD2121"))
        zones$fill_col[red_zones] <- color_palette(norm)
      }
      
      zones$popup_text <- lapply(1:nrow(zones), function(i){
        z <- zones[i,]
        if(is.na(z$zone_color)) return(paste0("<b>", z$zone, "</b><br>No data"))
        paste0("<b>", z$zone, "</b><br><b>Trips: </b>", ifelse(is.na(z$trip_count), "N/A", format(z$trip_count, big.mark = ",")), "<br>",
               "<b>Efficiency: </b> $", ifelse(is.na(z$avg_efficiency), "N/A", round(z$avg_efficiency,2)), "/hr")
      })
      
      leafletProxy("map") %>%
        clearShapes() %>%
        clearControls() %>%
        addPolygons(
          data = zones,
          fillColor = ~fill_col,
          fillOpacity = 0.7,
          color = "white",
          weight = 1,
          popup = ~popup_text,
          label = ~paste(zone, ":", ifelse(is.na(zone_color), "No Data", zone_color)),
          highlightOptions = highlightOptions(weight = 3, color = "#666", bringToFront = TRUE)
        ) %>%
        addLegend(
          colors = c("#2ca02c", "#f7d94c", "#ff8c42", "#d62728", "#800080"),
          labels = c("Green: Top Pick Areas", "Yellow: Fast Trip Areas",
                     "Orange: Busy Pickup Areas", "Red: Low Opportunity Areas", "Purple: Dangerous Areas"),
          title = "Zone Category",
          position = "bottomright"
        )
      
      # Add user location if available
      if(!is.null(input$user_lat) && !is.null(input$user_lng)) {
        leafletProxy("map") %>%
          addCircleMarkers(lng = input$user_lng, lat = input$user_lat, 
                           radius = 6, fillColor = "blue", fillOpacity = 1, 
                           color = "white", weight = 2, 
                           popup = "You are here", 
                           group = "user_location") %>%
          addCircles(lng = input$user_lng, lat = input$user_lat,
                     radius = 5000, color = "blue", weight = 2,
                     fillOpacity = 0.05, fillColor = "blue",
                     group = "user_location_radius",
                     options = pathOptions(interactive = FALSE))
      }
      
    })

  # info table at the bottom
  output$table <- renderDT({ 
    filtered_zones() %>% 
      st_drop_geometry() %>% 
      filter(!is.na(zone_color)) %>%
      select(zone, borough, trip_count, avg_efficiency, zone_color) %>% #variables to show 
      datatable() 
    })
}

shinyApp(ui, server)