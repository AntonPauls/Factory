# * Here you must define your `Factory` class.
# * Each instance of Factory could be stored into variable. The name of this variable is the name of created Class
# * Arguments of creatable Factory instance are fields/attributes of created class
# * The ability to add some methods to this class must be provided while creating a Factory
# * We must have an ability to get/set the value of attribute like [0], ['attribute_name'], [:attribute_name]
#
# * Instance of creatable Factory class should correctly respond to main methods of Struct
# - each
# - each_pair
# - dig
# - size/length
# - members
# - select
# - to_a
# - values_at
# - ==, eql?

module Factory
  def self.new(*args, &block)
    raise ArgumentError, 'at least one member required' if args.empty?

    if args.first.is_a?(String)
      const_name, *members = args
      klass = build_class(members, &block)
      const_set(const_name,klass)
    else
      members = args
      build_class(members, &block)
    end
  end

  def self.build_class(members, &block)
    members = members.map!(&:to_sym)

    Class.new do
      include Enumerable

      # ---- class-level API ----
      define_singleton_method(:members) { members.dup }

      # ---- instance ----
      define_method(:initialize) do |*values|
        if values.length > members.length
          raise ArgumentError, "wrong number of arguments (given #{values.length}, expected #{members.length} or fewer)"
        end

        @__values__ = Array.new(members.length)
        members.each_with_index do |_, i|
          @__values__[i] = values[i]
        end
      end

      members.each_with_index do |name, idx|
        define_method(name) { @__values__[idx] }
        define_method("#{name}=") { |v| @__values__[idx] = v }
      end

      # lookup helper
      define_method(:__index_for__) do |key|
        case key
        when Integer
          key
        when String, Symbol
          m = key.to_sym
          i = members.index(m)
          i
        else
          nil
        end
      end
      private :__index_for__

      # []
      define_method(:[]) do |key|
        i = __index_for__(key)
        i ? @__values__[i] : nil
      end

      # []=
      define_method(:[]=) do |key, value|
        i = __index_for__(key)
        raise NameError, "no member #{key.inspect}" unless i
        @__values__[i] = value
      end

      # dig
      define_method(:dig) do |*keys|
        obj = self
        keys.each do |k|
          if obj.is_a?(self.class)
            obj = obj[k]
          elsif obj.respond_to?(:dig)
            obj = obj.dig(k)
          elsif obj.is_a?(Hash)
            obj = obj[k]
          elsif obj.is_a?(Array)
            unless k.is_a?(Integer)
              raise TypeError, "no implicit conversion of #{k.class} into Integer"
            end
            obj = obj[k]
          else
            return nil
          end
          return nil if obj.nil?
        end
        obj
      end

      # each over values (for Enumerable)
      define_method(:each) do |&blk|
        return enum_for(:each) unless blk
        @__values__.each(&blk)
        self
      end

      # each_pair
      define_method(:each_pair) do |&blk|
        return enum_for(:each_pair) unless blk
        members.each_with_index { |name, i| blk.call(name, @__values__[i]) }
        self
      end

      # equality
      define_method(:==) do |other|
        other.is_a?(self.class) && other.to_a == to_a
      end

      # size/length
      define_method(:length) { members.length }
      alias_method :size, :length

      # members
      define_method(:members) { members.dup }

      # to_a / values_at
      define_method(:to_a) { @__values__.dup }
      define_method(:values_at) { |*idxs| to_a.values_at(*idxs) }

      class_eval(&block) if block_given?
    end
  end
  private_class_method :build_class
end