# 🍣 Sinaloa Rush

**Sinaloa Rush** es un videojuego *endless runner* 3D para móviles, en pantalla vertical, hecho con **Godot 4.7**. Controlas al **Pirata de Culiacán**, un amante del sushi estilo sinaloense que recoge las piezas que un chef dejó caer en las calles mientras este lo persigue por los puntos más emblemáticos de Sinaloa.

[Juego](docs/gameplay.png)

## 🎮 Jugabilidad

- Corre sin parar, esquiva obstáculos y recoge la mayor cantidad de sushis posible.
- Si tropiezas con un obstáculo, el chef (Sushero) te alcanza. Si vuelves a fallar, pierdes la partida.
- La dificultad aumenta conforme recorres más metros.
- Puedes correr por encima de algunos obstáculos, como el bloque.

### Coleccionables

- **Sushis:** suman puntos.

### Powerups temporales

| Powerup | Efecto |
|---|---|
| 🍴 Tenedor | Atrae los sushis más lejanos. |
| 🌶️ Chile | Te permite saltar más alto. |
| 🚗 Carro volador | Vuelas sobre la carretera, avanzas más rápido, recoges sushis en el aire y el chef se queda atrás. Es el más difícil de conseguir. |

### Escenarios

El recorrido pasa por zonas de Sinaloa con decoración propia: arco de "Bienvenidos a Sinaloa", señales de alto, palmeras en los costados de la carretera y un letrero que anuncia la llegada a Mazatlán.

## ✨ Características

- Modelos 3D propios: Pirata, chef, sushi, tenedor, chile, carro, obstáculos y decoración.
- Animaciones del personaje: correr, saltar, deslizarse, chocar, derrota y conducir el carro volador.
- Flujo de arranque completo: intro del equipo → menú principal → cinemática de la historia → juego.
- Menú de pausa y menú de ajustes (desde el menú principal y desde la pausa).
- Música que se pausa y se reanuda con el juego, y se corta al perder o al estar en el menú principal.
- Dificultad progresiva según la distancia recorrida.

## 🛠️ Tecnologías

- **Motor:** Godot 4.7
- **Plataforma:** Android (móvil, orientación vertical)
- **Modelado y animación:** modelos 3D propios, animaciones con Mixamo
- **Control de versiones:** Git y GitHub

## ▶️ Cómo ejecutarlo

1. Instala [Godot 4.7](https://godotengine.org/download).
2. Clona este repositorio:
   ```bash
   git clone https://github.com/lmac2701/SinaloaRush.git
   ```
3. Abre Godot, da clic en **Importar** y selecciona el archivo `project.godot`.
4. Presiona **F5** para ejecutar el juego.

Para instalarlo en un celular, exporta el proyecto como Android desde **Proyecto → Exportar**.

## 🕹️ Controles

- Deslizar a los lados: cambiar de carril
- Deslizar hacia arriba: saltar
- Deslizar hacia abajo: deslizarse

## 👥 Equipo

- Macario López: Programación
- Kevin Rocha: Diseño de niveles
- Maria Castañeda: Arte, Sonido y UI/General

## 📌 Estado del proyecto

En desarrollo. Próximamente: pruebas beta con jugadores y nuevas zonas de Sinaloa.
