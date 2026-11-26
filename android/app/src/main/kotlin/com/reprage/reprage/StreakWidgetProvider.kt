package com.reprage.reprage

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class StreakWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.streak_widget).apply {
                // Tapping anywhere on the widget launches the app directly to the workout logging bottom sheet
                val pendingIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("reprage://log_workout")
                )
                setOnClickPendingIntent(R.id.widget_container, pendingIntent)

                val streakCount = widgetData.getInt("widget_streak_count", 0)
                val statusText = widgetData.getString("widget_status_text", "Come back soon!") ?: "Come back soon!"
                val level = widgetData.getInt("widget_level", 1)
                val assetName = widgetData.getString("widget_asset", "max_level_1") ?: "max_level_1"

                // 1. Top Center/Left: Flame icon + large bold Streak Number
                setTextViewText(R.id.widget_streak_count, "🔥 $streakCount")

                // 2. Left Side: Short status quote (2 lines max, bold white text)
                setTextViewText(R.id.widget_status_text, statusText)

                // 3. Right Side: Transparent PNG of the 3D character (max_level_X.png)
                val imageResId = context.resources.getIdentifier(
                    assetName,
                    "drawable",
                    context.packageName
                )
                if (imageResId != 0) {
                    setImageViewResource(R.id.widget_mascot_image, imageResId)
                } else {
                    setImageViewResource(R.id.widget_mascot_image, R.drawable.max_level_1)
                }

                // 4. Background surface matching the active escalation level
                val bgResId = when (level) {
                    0 -> R.drawable.widget_background_completed
                    1 -> R.drawable.widget_background_level1
                    2 -> R.drawable.widget_background_level2
                    3 -> R.drawable.widget_background_level3
                    4 -> R.drawable.widget_background_level4
                    5 -> R.drawable.widget_background_level5
                    6 -> R.drawable.widget_background_level6
                    else -> R.drawable.widget_background_level1
                }
                setInt(R.id.widget_container, "setBackgroundResource", bgResId)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
