# Planly

## Descripción
Planly es una aplicación para el diseño de planos de viviendas y/o locales. La idea es que un usuario sin conocimientos técnicos, pueda elaborar planos a escala de forma sencilla pero lo más completos posibles. Lógicamente no va a cubrir las capacidades de software específico y profesional, pero sí acercarse para que usuarios amateurs que quieran hacer pequeñas reformas o amueblar sus casas puedan tener una estimación del espacio disponible con medidas, ángulos, ubicaciones de fontanería, instalaciones de puertas, ventanas y cableado eléctrico.

En resumidas cuentas, debe ser una especie de "modo construcción de los Sims", pero más profesional y simple.

## Funciones
### Diseño
La aplicación funciona en modo 2D y 3D. Cuando se activa el modo 2D muestra un plano estándar en vista cenital desde donde el usuario puede trazar líneas para dibujar los muros de la vivienda. Las opciones de muros son las siguientes:
- Un muro dibujado pueda adherirse a uno ya existente para formar una estancia nueva o dividirla
- Un muro se pueda mover libremente una vez dibujado o rotarse
- Si varios muros han formado una estancia, se debe poder mover sus vértices para redimensionarlo o cambiar su forma
- Un muro tiene un grosor y un largo y ambos pueden cambiar de tamaño
- Cada vez que se crea un muro nuevo, se visualiza a su lado sus dimensiones y se forma una estancia o se adhiere a otro muro, se debe mostrar el ángulo en grados que conforman
- Las medidas y los ángulos se deben actualizar con cada modificación de los muros o cambios de posición o rotación

Además, en este modo el usuario también puede colocar columnas, ventanas y puertas con un tamaño personalizado para cada uno.

Cuando el usuario cambia al modo 3D, puede hacer algunas acciones adicionales (además de las mismas del modo 2D):
- Colocar puntos de electricidad (lámparas de techo y enchufes). Para ello, podrá indicar un origen del cableado (tablero eléctrico) y a partir de ahí definir las rutas para el cableado eléctrico o de red (tubos corrugados) y las cajetillas de interconexión entre estancias, así como los enchufes e interruptores. Para ello, indicará una lista de puntos en el plano 3D haciendo clic en la parte del muro por donde irá la ruta de cables y Planly renderizará en tiempo real el paso del tubo corrugado, enchufes, interruptores y cajetillas. Para que esto sea posible, previamente debe existir muros por donde pasarán los cables. Las rutas también podrán ir por el techo o por el suelo.
- Colocar puntos de agua (tuberías, desagües, llaves de paso, elementos de fontanería y grifos) de una forma idéntica a los puntos de electricidad.

En el modo 3D, se podrá visualizar las ventanas y puertas, además de moverlas, cambiar de tamaño o de lugar. Además, se pueden añadir más elementos a los muros y personalizarlos:
- Añadir rodapiés
- Añadir remates superiores
- Cambiar la pintura o papel pintado
- Cambiar el suelo con distintos materiales (madera, mármol, gres, etc).

Además, dentro de la configuración del proyecto se debe poder configurar la orientación del inmueble (norte, sur, este u oeste) lo cual se tendrá en cuenta cuando se simule la iluminación (el usuario podrá cambiar la hora del día para estimar cómo entraría la luz por cada ventana o puerta que diese al exterior).

Por último, Planly debe poder añadir mobiliario a escala tanto en el modo 2D como en el modo 3D, pero con un detalle importante a tener en cuenta:
- En el modo 3D el usuario podrá cargar modelos 3D que incluirá la propia aplicación o importar sus propios modelos 3D y añadirlos al plano, moverlos, rotarlos o cambiarles el tamaño si lo desea. La aplicación no bloquea un modelo que se sale de los límites de una estancia, pero lo pinta en rojo para indicar que está fuera de los límites indicando cuántos centímetros se sale de la misma (o pulgadas si el usuario tiene esta unidad de medida configurada).
- En el modo 2D, el usuario podrá cargar los mismos modelos 3D pero visualizándolos en 2D (vista cenital). Para esto se puede crear una versión del mismo en esta vista para que sea más rápido utilizando un formato concreto que permita cambiar sus tamaños si el usuario lo requiere. La diferencia aquí radica en que el usuario además puede añadir formas geométricas que representen objetos, por ejemplo un rectángulo con las dimensiones de un armario (ancho y largo), simplemente para saber si el mismo cabe dentro de una habitación. Cuando el usuario pase al modo 3D usando estas formas simples, Planly renderizará estas formas como objetos planos 3D sencillos.

Cada vez que el usuario añada un elemento de mobiliario nuevo, Planly le dará la opción de ajustarlo a la pared y si tapa algún enchufe, interruptor, grifo, ventana o puerta (o dificulta su apertura) deberá indicarlo. Habrá ciertos elementos que requieran una pared para que pueda hubicarse como cuadros o estantes.

### Proyecto
Plany debe poder realizar lo siguiente para cada proyecto:
- Renderizar las estancias en 3D simulando iluminación en tiempo real en calidad reducida y en calidad alta cuando genere un render (foto).
- Exportar el plano en JPG o PDF de todo el plano incluyendo la escala y orientación.
- Al guardar el proyecto, debe incluir los modelos personalizado para que cuando se importe en otro dispositivo no se pierdan. Los modelos por defecto no hace falta y que los incluye la propia aplicación.
- Planly debe permitir el sistema métrico internacional o el sistema imperial (configuración básica de la aplicación).
- Planly debe permitir hacer zoom en el modo 2D sin perder calidad de imagen y en el modo 3D debe tener un entorno en donde el usuario pueda desplazarse en todos los ejes, acercarse y alejarse (como si por ejemplo fuera el motor Unity 3D).
- El usuario debe poder importar modelos 3D de mobiliario, enchufes, interruptores, grifos, ventanas y puertas. Para ello, se puede tomar como ejemplo modelos .obj o los propios de IKEA (aquí tienes un artículo que habla sobre ellos: https://korben.info/es/descarga-los-modelos-3d-de-ikea-para-blender-unity-o-maya.html). Estos modelos se instalarán en la instalación general de la aplicación y estarán disponibles en cualquier proyecto. Cuando se usen en un proyecto concreto, el sistema lo guardará junto con los datos del proyecto y cuando se abra en otro dispositivo, Planly verificará antes si está disponible en esa librería y si no lo está lo instalará.
- El usuario podrá importar distintos tipos de suelos o papel pintado para las paredes.
- Por cada modelo de mobiliario, enchufe, grifo, interruptor, azulejos, papel pintado, pintura se podrá definir un precio para que al final del diseño se pueda dar una estimación del coste de la reforma.

### Implementación
Ya hay varias funciones implementadas para esta nueva definición. Se deberá reutilizar las que se puedan, desechar las que sobren y añadir las nuevas, haciendo todos los ajutes de UI/UX que hagan falta. Además, debe incluir:
- Modo oscuro, claro y sistema
- Atajos de teclado
- Acerca de
- Diseño profesional con calidad de grado empresarial

## Tecnología
Vala + GTK4 + libadwaita 1.9 + todas las librerías que se estimen necesarias

## Plataformas disponibles
- Debian/Ubuntu
- Fedora
- AppImage
- Flatpak
- macOS
