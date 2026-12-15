namespace Planly.Geometry {

    // Texture coordinates, in the 0..1 range for a single tile.
    public struct Vec2
    {
        public float u;
        public float v;

        public Vec2 (float u, float v)
        {
            this.u = u;
            this.v = v;
        }
    }
}
