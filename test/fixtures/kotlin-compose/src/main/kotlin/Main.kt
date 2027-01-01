// A shelf counter in Compose for Desktop. Up and Down change it, so a LiveNiro script can drive it.
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.key.*
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Window
import androidx.compose.ui.window.application
import androidx.compose.ui.window.rememberWindowState

fun main() = application {
    var books by remember { mutableStateOf(0) }
    Window(
        onCloseRequest = ::exitApplication,
        title = "Compose shelf",
        state = rememberWindowState(width = 900.dp, height = 600.dp),
        onKeyEvent = {
            if (it.type == KeyEventType.KeyDown && it.key == Key.DirectionUp) { books++; true }
            else if (it.type == KeyEventType.KeyDown && it.key == Key.DirectionDown) { books = maxOf(0, books - 1); true }
            else false
        },
    ) {
        MaterialTheme(colorScheme = lightColorScheme(primary = Color(0xFF0B0C0F))) {
            Column(
                Modifier.fillMaxSize().background(Color(0xFFF6F7F9)).padding(32.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center,
            ) {
                Text("$books", fontSize = 128.sp, fontWeight = FontWeight.Bold, color = Color(0xFF0B0C0F))
                Text(if (books == 1) "book on the shelf" else "books on the shelf", fontSize = 24.sp, color = Color(0xFF3D7BFF), fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.height(24.dp))
                Button(onClick = { books++ }) { Text("Add a book") }
                Spacer(Modifier.height(12.dp))
                Text("Up adds a book, Down takes one off", color = Color(0xFF6B7280))
            }
        }
    }
}
